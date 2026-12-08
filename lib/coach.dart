import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'awareness.dart';
import 'models.dart';
import 'notifications.dart';
import 'store.dart';

/// The AI scheduler: Claude reads the log and writes the Insights cards plus the
/// three daily reminders for the next 7 days. Rewritten whenever the log changes.
/// Your API key is stored encrypted on this phone and only sent to Anthropic.
class Coach {
  static const model = 'claude-haiku-5-5';
  static const days = 7;
  static const _keyName = 'claude_api_key';
  static const _storage = FlutterSecureStorage();
  static const _cacheKey = 'ai_brief_v1';

  static String? _key;
  static bool _loaded = false;

  /// The latest brief Claude wrote (null until the first one arrives).
  static final brief = ValueNotifier<Brief?>(null);

  /// True while Claude is writing; [error] holds the last failure, if any.
  static final busy = ValueNotifier<bool>(false);
  static final error = ValueNotifier<String?>(null);

  static Timer? _debounce;
  static String? _inFlight;

  // ---------------- key ----------------

  static Future<String?> apiKey() async {
    if (!_loaded) {
      _loaded = true;
      try {
        _key = await _storage.read(key: _keyName);
      } catch (e) {
        debugPrint('Coach: reading key failed: $e');
      }
    }
    return _key;
  }

  static Future<void> setKey(String? key) async {
    final k = key?.trim();
    _key = (k == null || k.isEmpty) ? null : k;
    _loaded = true;
    if (_key == null) {
      await _storage.delete(key: _keyName);
    } else {
      await _storage.write(key: _keyName, value: _key);
    }
  }

  // ---------------- HTTP ----------------

  static Future<http.Response> _post(String key, Map<String, dynamic> body) => http
      .post(
        Uri.parse('https://api.anthropic.com/v1/messages'),
        headers: {
          'x-api-key': key,
          'anthropic-version': '2026-10-21',
          'content-type': 'application/json',
          'anthropic-dangerous-direct-browser-access': 'true', // only matters in the web preview
        },
        body: jsonEncode(body),
      )
      .timeout(const Duration(seconds: 120));

  static String _error(http.Response r) {
    try {
      final m = (jsonDecode(r.body) as Map)['error']?['message'];
      if (m is String && m.isNotEmpty) return m;
    } catch (_) {}
    return switch (r.statusCode) {
      401 => 'That API key was rejected. Check it in Settings.',
      429 => 'Too many requests right now. Try again in a minute.',
      _ => 'Claude returned an error (${r.statusCode}).',
    };
  }

  /// Tiny call to check the key works. Returns null on success, or an error message.
  static Future<String?> test(String key) async {
    try {
      final r = await _post(key, {
        'model': model,
        'max_tokens': 1024,
        'output_config': {'effort': 'low'},
        'messages': [
          {'role': 'user', 'content': 'Reply with the single word: ready'}
        ],
      });
      return r.statusCode == 200 ? null : _error(r);
    } catch (e) {
      return 'Could not reach Claude. Check your internet connection.';
    }
  }

  // ---------------- prompt ----------------

  static const _system = '''You are the coach inside Hero Time, a habit tracker. From the user's log you write two things: the Insights screen, and the three phone reminders for each of the next 7 days.

Voice: straight talk. Talk like a close friend who calls them out: short, punchy sentences, plain words, a little humour is fine. If a name is given, use it now and then; otherwise don't address them by name. Never insulting, never preachy.

Rules:
- The facts you are given are everything the app knows: which habits were done (true), missed (false) or not logged (null) each day, notes on days, tags, each habit's priority and the user's own "why". Use only facts that appear there. Never invent mood, weight, hours of sleep or anything else that isn't tracked.
- "quit" habits count clean days: true means they stayed clean, false means they gave in.
- Priority decides how hard you push: Non-negotiable slips get the hardest line, Lighter ones a light touch.
- Quote the user's "why" or today's note when it helps; quote it exactly.
- Health statements stay general and accurate (for example: strength fades after a few weeks without training). No medical advice.
- Each card is about one habit only.

Insights:
- verdict: the one-line read on today and one supporting line.
- One card per habit, using its id. "headline" is the hard fact with numbers; "body" is what it costs them (if slipping) or what it is building (if going well); "act" is one specific thing to do today (empty string if the habit is going well).

Reminders: for each day, day 0 = today, write
- morning (sent early): the one thing to fix or protect that day, and a concrete move. It must also cover every habit in the log in a few words (for example "Yesterday: gym ✕, sleep ✓, sugar ✓"), so no activity is left out.
- midday: hold the line on a temptation or the habit most at risk that afternoon, and give credit to any habit going strong.
- night: log honestly (✓ or ✕), name every habit still open, and set up tomorrow.
Praise matters as much as pressure: when a habit is going well, say so plainly and say what it is building. When everything is on track, the reminders celebrate it.
Days 1-6 are written now but sent later, so phrase them so they still hold whatever happens before then (e.g. "if the gym is ✕ again today, that's N days"). Vary the wording day to day; never repeat a line.
Titles at most 40 characters; bodies at most 280 characters. Notifications are read on a lock screen.''';

  static Map<String, dynamic> _schemaText(String what) => {'type': 'string', 'description': what};
  static final Map<String, dynamic> _note = {
    'type': 'object',
    'additionalProperties': false,
    'required': ['title', 'body'],
    'properties': {'title': _schemaText('Notification title.'), 'body': _schemaText('Notification text.')},
  };
  static final Map<String, dynamic> _schema = {
    'type': 'object',
    'additionalProperties': false,
    'required': ['verdict', 'cards', 'days'],
    'properties': {
      'verdict': {
        'type': 'object',
        'additionalProperties': false,
        'required': ['title', 'body'],
        'properties': {'title': _schemaText('One line on today.'), 'body': _schemaText('One supporting line.')},
      },
      'cards': {
        'type': 'array',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': ['id', 'headline', 'body', 'act'],
          'properties': {
            'id': _schemaText('The habit id.'),
            'headline': _schemaText('The hard fact, with numbers.'),
            'body': _schemaText('What it costs, or what it is building.'),
            'act': _schemaText('One thing to do today, or empty if on track.'),
          },
        },
      },
      'days': {
        'type': 'array',
        'description': 'Exactly 7 entries, day 0 = today.',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': ['morning', 'midday', 'night'],
          'properties': {'morning': _note, 'midday': _note, 'night': _note},
        },
      },
    },
  };

  /// Facts only: no wording from the app.
  static Map<String, dynamic> facts(AppStore s) {
    final a = Awareness(s);
    final today = todayKey();
    String day(int d) {
      final t = dayDate(d);
      return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')} (${weekdayShort[t.weekday - 1]})';
    }

    return {
      if (s.settings.petName.trim().isNotEmpty) 'name': s.settings.petName.trim(),
      'today': day(today),
      'reminder_times': [
        for (final sl in s.settings.slots) '${sl.hour.toString().padLeft(2, '0')}:${sl.minute.toString().padLeft(2, '0')}${sl.on ? '' : ' (off)'}'
      ],
      'still_open_today': [for (final h in s.pendingToday) h.name],
      'habits': [
        for (final r in a.reads)
          {
            'id': r.h.id,
            'name': r.h.name,
            'kind': r.h.isQuit ? 'quit (true = stayed clean)' : 'build (true = done)',
            'priority': r.h.priority.label,
            'weekly_target': r.h.target,
            if (r.h.why.trim().isNotEmpty) 'why': r.h.why.trim(),
            'status': const ['going well', 'recovering', 'slipping', 'critical'][r.severity],
            'current_done_streak': r.okRun,
            'current_missed_streak': r.missRun,
            'last_14_days': {
              for (var d = today - 13; d <= today; d++)
                day(d): () {
                  final e = s.entry(r.h.id, d);
                  if (e == null) return null;
                  return {
                    'done': e.done,
                    if (e.note.trim().isNotEmpty) 'note': e.note.trim(),
                    if (e.tags.isNotEmpty) 'tags': e.tags,
                  };
                }(),
            },
          },
      ],
    };
  }

  // ---------------- scheduling the rewrite ----------------

  /// Loads the cached brief. Call once at startup.
  static Future<void> init() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_cacheKey);
      if (raw != null) brief.value = Brief.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Coach: reading cache failed: $e');
    }
  }

  /// Asks Claude for a fresh brief a few seconds after the log stops changing.
  /// Skips the call when the facts haven't changed since the last brief.
  static void refresh(AppStore s, {bool force = false}) {
    _debounce?.cancel();
    _debounce = Timer(Duration(seconds: force ? 0 : 4), () => _run(s, force: force));
  }

  static Future<void> _run(AppStore s, {bool force = false}) async {
    if (s.habits.isEmpty) return;
    final key = await apiKey();
    if (key == null) {
      error.value = null;
      return;
    }
    final f = facts(s);
    final sig = jsonEncode(f);
    if (!force && (brief.value?.sig == sig || _inFlight == sig)) return;
    _inFlight = sig;
    busy.value = true;
    try {
      final b = await _write(key, f, sig);
      brief.value = b;
      error.value = null;
      final p = await SharedPreferences.getInstance();
      await p.setString(_cacheKey, jsonEncode(b.toJson()));
      Reminders.reschedule(s);
    } catch (e) {
      error.value = '$e';
      debugPrint('Coach: brief failed: $e');
    } finally {
      _inFlight = null;
      busy.value = false;
    }
  }

  static Future<Brief> _write(String key, Map<String, dynamic> f, String sig) async {
    http.Response r;
    try {
      r = await _post(key, {
        'model': model,
        'max_tokens': 16000,
        'system': _system,
        'output_config': {
          'effort': 'medium',
          'format': {'type': 'json_schema', 'schema': _schema},
        },
        'messages': [
          {'role': 'user', 'content': 'The log:\n${const JsonEncoder.withIndent(' ').convert(f)}'}
        ],
      });
    } catch (_) {
      throw 'Could not reach Claude. Check your internet connection.';
    }
    if (r.statusCode != 200) throw _error(r);
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (j['stop_reason'] == 'refusal') throw 'Claude declined to write this one. Try again later.';
    if (j['stop_reason'] == 'max_tokens') throw 'Claude ran out of room. Try again.';
    final text = (j['content'] as List).cast<Map>().firstWhere((b) => b['type'] == 'text', orElse: () => {})['text'];
    if (text is! String) throw 'Claude sent back an empty reply. Try again.';
    return Brief.fromJson(jsonDecode(text) as Map<String, dynamic>, day: todayKey(), sig: sig);
  }
}

typedef Note = ({String title, String body});

class CoachCard {
  CoachCard(this.headline, this.body, this.act);
  final String headline, body, act;
}

class Brief {
  Brief({required this.day, required this.sig, required this.verdict, required this.cards, required this.days});

  /// The day (todayKey) this brief was written for; days[0] is that day.
  final int day;
  final String sig;
  final Note verdict;
  final Map<String, CoachCard> cards;
  final List<List<Note>> days;

  /// The three reminders for [d], or null if this brief doesn't cover it.
  List<Note>? remindersFor(int d) {
    final i = d - day;
    return i >= 0 && i < days.length ? days[i] : null;
  }

  bool get isToday => day == todayKey();

  static Note _n(Object? j) {
    final m = (j as Map?) ?? const {};
    return (title: '${m['title'] ?? ''}', body: '${m['body'] ?? ''}');
  }

  factory Brief.fromJson(Map<String, dynamic> j, {int? day, String? sig}) => Brief(
        day: day ?? (j['day'] as num).toInt(),
        sig: sig ?? (j['sig'] ?? '') as String,
        verdict: _n(j['verdict']),
        cards: {
          for (final c in (j['cards'] as List? ?? const []).cast<Map>())
            '${c['id']}': CoachCard('${c['headline'] ?? ''}', '${c['body'] ?? ''}', '${c['act'] ?? ''}'),
        },
        days: [
          for (final d in (j['days'] as List? ?? const []).cast<Map>()) [_n(d['morning']), _n(d['midday']), _n(d['night'])],
        ],
      );

  Map<String, dynamic> toJson() => {
        'day': day,
        'sig': sig,
        'verdict': {'title': verdict.title, 'body': verdict.body},
        'cards': [
          for (final e in cards.entries) {'id': e.key, 'headline': e.value.headline, 'body': e.value.body, 'act': e.value.act}
        ],
        'days': [
          for (final d in days)
            {
              for (final (i, k) in const ['morning', 'midday', 'night'].indexed) k: {'title': d[i].title, 'body': d[i].body}
            }
        ],
      };
}
