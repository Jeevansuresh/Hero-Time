import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'awareness.dart';
import 'body.dart';
import 'gym.dart';
import 'models.dart';
import 'nutrition.dart';
import 'notifications.dart';
import 'store.dart';

/// The AI scheduler: Claude reads the log and writes the Analysis and Actions tabs plus the
/// three daily reminders for the next 7 days. Rewritten whenever the log changes.
/// Your API key is stored encrypted on this phone and only sent to Anthropic.
class Coach {
  static const model = 'claude-sonnet-5-5';
  static const days = 7;
  static const _keyName = 'claude_api_key';
  static const _storage = FlutterSecureStorage();
  static const _cacheKey = 'ai_brief_v3';

  static String? _key;
  static bool _loaded = false;

  /// The latest brief Claude wrote (null until the first one arrives).
  static final brief = ValueNotifier<Brief?>(null);

  /// True while Claude is writing; [error] holds the last failure, if any.
  static final busy = ValueNotifier<bool>(false);
  static final error = ValueNotifier<String?>(null);

  // Sonnet 5.5 list prices, US$ per million tokens.
  static const _inPrice = 2.0, _outPrice = 10.0, _cacheReadPrice = 0.10, _cacheWritePrice = 2.5;
  static const _usageKey = 'ai_usage_v1';

  /// Spend per day: day key -> {calls, in, out, usd}. Updated after every call.
  static final usage = ValueNotifier<Map<int, Map<String, num>>>({});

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

  /// Adds one call's token usage (from the API reply) to the running bill.
  static Future<void> _record(http.Response r) async {
    try {
      final u = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['usage'] as Map?;
      if (u == null) return;
      num n(String k) => (u[k] as num?) ?? 0;
      final usd = n('input_tokens') * _inPrice / 1e6 +
          n('output_tokens') * _outPrice / 1e6 +
          n('cache_read_input_tokens') * _cacheReadPrice / 1e6 +
          n('cache_creation_input_tokens') * _cacheWritePrice / 1e6;
      final m = Map<int, Map<String, num>>.from(usage.value);
      final d = todayKey();
      final cur = Map<String, num>.from(m[d] ?? const {'calls': 0, 'in': 0, 'out': 0, 'usd': 0});
      cur['calls'] = cur['calls']! + 1;
      cur['in'] = cur['in']! + n('input_tokens') + n('cache_read_input_tokens') + n('cache_creation_input_tokens');
      cur['out'] = cur['out']! + n('output_tokens');
      cur['usd'] = cur['usd']! + usd;
      m[d] = cur;
      usage.value = m;
      final p = await SharedPreferences.getInstance();
      await p.setString(_usageKey, jsonEncode({for (final e in m.entries) '${e.key}': e.value}));
    } catch (e) {
      debugPrint('Coach: usage not recorded: $e');
    }
  }

  /// Totals for the days from [from] to today: (calls, input tokens, output tokens, US$).
  static ({int calls, int input, int output, double usd}) spend({int? from}) {
    var c = 0, i = 0, o = 0;
    var usd = 0.0;
    usage.value.forEach((d, v) {
      if (from != null && d < from) return;
      c += v['calls']!.toInt();
      i += v['in']!.toInt();
      o += v['out']!.toInt();
      usd += v['usd']!.toDouble();
    });
    return (calls: c, input: i, output: o, usd: usd);
  }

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
      if (r.statusCode == 200) await _record(r);
      return r.statusCode == 200 ? null : _error(r);
    } catch (e) {
      return 'Could not reach Claude. Check your internet connection.';
    }
  }

  // ---------------- prompt ----------------

  static const _system = '''You are the coach inside Hero Time, a habit and body tracker. From the user's log you write three things: the Analysis tab, the Actions tab, and the three phone reminders for each of the next 7 days.

Voice: straight talk. Talk like a close friend who calls them out: short, punchy sentences, plain words, a little humour is fine. If a name is given, use it now and then; otherwise don't address them by name. Never insulting, never preachy.

Rules:
- The facts you are given are everything the app knows: habits done (true), missed (false) or not logged (null) each day, notes, tags (for the gym these are the muscles trained), each habit's priority and the user's own "why", plus body data when present: logged weights, the weight goal (lose or gain, kg per week, optional target), daily step totals with approximate walking calories, gym session and muscle counts, and food logged per day (calories, protein, carbs, fat, fiber, added sugar) against a daily calorie target, and activities (sports, workouts) with calories burned. Use only facts that appear there. Never invent mood, hours of sleep, food on days with nothing logged, or anything else that isn't tracked.
- "quit" habits count clean days: true means they stayed clean, false means they gave in.
- Priority decides how hard you push: Non-negotiable slips get the hardest line, Lighter ones a light touch.
- Connect the dots between steps, gym sessions and the weight trend whenever the data allows (e.g. weeks with more gym days or more steps vs what the scale did). Calorie numbers are estimates; say "about".
- Quote the user's "why" or today's note when it helps; quote it exactly.
- Health statements stay general and accurate (for example: strength fades after a few weeks without training; skipping legs for weeks leaves strength imbalances). No medical advice, no diagnosis.

Analysis tab (use exactly this format, nothing else):
- analysis: one item per habit that matters plus one each for "weight", "steps", "gym" and "food" when that data exists. Put the worst first. "area" is the habit id or weight/steps/gym/food. "status" is bad, watch or good. "title" is the hard fact with numbers, one line. Then five short parts, each one to three plain sentences, specific to this user's numbers:
  - "lacking": what's lacking.
  - "going_wrong": what's going wrong (for good items: what's going right).
  - "side_effects": the possible side effects if this continues (for good items: what it is building).
  - "affects_you": how it could affect this user and their goal, using their why when given.
  - "why_today": why not slipping today matters.
- For gym, judge muscle balance from the muscle counts and last-hit dates (e.g. legs not trained in 3 weeks).

Actions tab:
- actions: 4 to 8 concrete, specific actions drawn from what you observed. Put the single most important one first. Each has "when" (Now, Today, Tonight or This week), "area" (as above), a short "title" (an instruction, under 60 characters) and "detail" (one sentence: why, with the number that justifies it). Include step targets, which muscles to train next, weigh-in reminders and pace adjustments when relevant.

Reminders: for each day, day 0 = today, write
- morning (sent early): the one thing to fix or protect that day, and a concrete move. It must also cover every habit in a few words (for example "Yesterday: gym ✕, sleep ✓, sugar ✓") and yesterday's steps when known.
- midday: hold the line on a temptation or the habit most at risk that afternoon, and give credit to any habit going strong.
- night: log honestly (✓ or ✕), name every habit still open, and set up tomorrow.
Praise matters as much as pressure. Days 1-6 are written now but sent later, so phrase them so they still hold whatever happens before then. Vary the wording day to day; never repeat a line.
Titles at most 40 characters; bodies at most 280 characters. Notifications are read on a lock screen.''';

  static Map<String, dynamic> _schemaText(String what) => {'type': 'string', 'description': what};
  static Map<String, dynamic> _obj(Map<String, Map<String, dynamic>> props) => {
        'type': 'object',
        'additionalProperties': false,
        'required': props.keys.toList(),
        'properties': props,
      };
  static final Map<String, dynamic> _note = _obj({'title': _schemaText('Notification title.'), 'body': _schemaText('Notification text.')});
  static final Map<String, dynamic> _schema = _obj({
    'analysis': {
      'type': 'array',
      'items': _obj({
        'area': _schemaText('Habit id, or weight, steps, gym or food.'),
        'status': {'type': 'string', 'enum': ['bad', 'watch', 'good']},
        'title': _schemaText('The hard fact, with numbers.'),
        'lacking': _schemaText("What's lacking."),
        'going_wrong': _schemaText("What's going wrong (or right)."),
        'side_effects': _schemaText('Possible side effects if it continues.'),
        'affects_you': _schemaText('How it affects this user and their goal.'),
        'why_today': _schemaText('Why not slipping today matters.'),
      }),
    },
    'actions': {
      'type': 'array',
      'items': _obj({
        'when': {'type': 'string', 'enum': ['Now', 'Today', 'Tonight', 'This week']},
        'area': _schemaText('Habit id, or weight, steps, gym or food.'),
        'title': _schemaText('Short instruction.'),
        'detail': _schemaText('Why, with the number behind it.'),
      }),
    },
    'days': {
      'type': 'array',
      'description': 'Exactly 7 entries, day 0 = today.',
      'items': _obj({'morning': _note, 'midday': _note, 'night': _note}),
    },
  });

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
      ...bodyFacts(s, day),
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

  /// Weight, goal, steps and gym facts. Today's steps are left out on purpose:
  /// they change all day and would trigger a rewrite on every sync.
  static Map<String, dynamic> bodyFacts(AppStore s, String Function(int) day) {
    final today = todayKey();
    final st = s.settings;
    final r = WeightReport(s.weights, lose: st.goalLose, rate: st.goalRate, targetKg: st.goalTargetKg, today: today);
    final kg = s.weightAt() ?? defaultWeightKg;
    final stepDays = [for (var d = today - 14; d < today; d++) if (s.steps.containsKey(d)) d];
    final gAll = GymStats(s);
    final g30 = GymStats(s, from: today - 29);
    final out = <String, dynamic>{
      'goal': {
        'direction': st.goalLose ? 'lose weight' : 'gain weight',
        'kg_per_week': st.goalRate,
        if (st.goalTargetKg != null) 'target_kg': st.goalTargetKg,
      },
      if (st.heightCm != null) 'height_cm': st.heightCm,
    };
    if (r.hasData) {
      out['weight'] = {
        'log': {
          for (final d in (s.weights.keys.where((d) => d >= today - 60).toList()..sort())) day(d): s.weights[d],
        },
        'latest_kg': r.latest,
        if (r.change7 != null) 'change_7_days_kg': double.parse(r.change7!.toStringAsFixed(2)),
        if (r.change30 != null) 'change_30_days_kg': double.parse(r.change30!.toStringAsFixed(2)),
        if (r.perWeek != null) 'trend_kg_per_week': double.parse(r.perWeek!.toStringAsFixed(2)),
        'pace_vs_goal': r.paceText,
        if (r.trendEta != null) 'target_at_current_trend': day(r.trendEta!),
      };
    }
    if (stepDays.isNotEmpty) {
      out['steps'] = {
        'daily_goal': st.stepGoal,
        'by_day': {
          for (final d in stepDays)
            day(d): {'steps': s.steps[d], 'approx_kcal': stepKcal(s.steps[d]!, kg, heightCm: st.heightCm)},
        },
      };
    }
    if (gAll.lastSession != null || gAll.muscles.isNotEmpty) {
      out['gym'] = {
        'sessions_all_time': gAll.sessions,
        'sessions_last_30_days': g30.sessions,
        if (gAll.lastSession != null) 'last_session': day(gAll.lastSession!),
        'muscle_sessions_all_time': gAll.muscles,
        'muscle_sessions_last_30_days': g30.muscles,
        'muscle_last_hit': {for (final e in gAll.lastHit.entries) e.key: day(e.value)},
      };
    }
    final kByDay = s.kcalByDay;
    final burned = s.burnedByDay;
    final actDays = [for (var d = today - 14; d < today; d++) if (burned.containsKey(d)) d];
    if (actDays.isNotEmpty) {
      out['activities'] = {
        'note': 'Workouts and sports with kcal burned above resting (ChatGPT estimate or entered by hand). These raise that day\'s food budget.',
        'by_day': {
          for (final d in actDays) day(d): [for (final a in s.activitiesOn(d)) {'name': a.name, 'minutes': a.minutes, 'kcal': a.kcal.round()}],
        },
      };
    }
    final foodDays = [for (var d = today - 14; d < today; d++) if (kByDay.containsKey(d)) d];
    if (foodDays.isNotEmpty) {
      final t = s.nutritionTargets;
      out['food'] = {
        'daily_kcal_target': t.kcal.round(),
        'estimated_burn_kcal': t.maintenance.round(),
        'protein_target_g': t.protein.round(),
        'added_sugar_limit_g': t.addedSugarLimit.round(),
        'note': 'Logged from ChatGPT estimates or by hand. Days not listed had nothing logged (unknown, not zero). Sugar is added sugar only.',
        'by_day': {
          for (final d in foodDays)
            day(d): () {
              final x = Totals.of(s.foodOn(d));
              return {
                'kcal': x.kcal.round(),
                'protein_g': x.protein.round(),
                'carbs_g': x.carbs.round(),
                'fat_g': x.fat.round(),
                'fiber_g': x.fiber.round(),
                'added_sugar_g': x.addedSugar.round(),
              };
            }(),
        },
      };
    }
    final patterns = bodyPatterns(
      steps: s.steps,
      weights: s.weights,
      gymDays: s.gymDays,
      lose: st.goalLose,
      rate: st.goalRate,
      stepGoal: st.stepGoal,
      heightCm: st.heightCm,
      today: today,
    );
    if (patterns.isNotEmpty) out['computed_patterns'] = patterns;
    return out;
  }

  // ---------------- scheduling the rewrite ----------------

  /// Loads the cached brief. Call once at startup.
  static Future<void> init() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_cacheKey);
      if (raw != null) brief.value = Brief.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final u = p.getString(_usageKey);
      if (u != null) {
        usage.value = {
          for (final e in (jsonDecode(u) as Map).entries)
            int.parse('${e.key}'): {for (final f in (e.value as Map).entries) '${f.key}': f.value as num},
        };
      }
    } catch (e) {
      debugPrint('Coach: reading cache failed: $e');
    }
  }

  /// Asks Claude for a fresh brief. Called when the app opens or comes back to the
  /// foreground (and on Retry); skips the call when the facts haven't changed.
  static void refresh(AppStore s, {bool force = false}) {
    _debounce?.cancel();
    _debounce = Timer(Duration(seconds: force ? 0 : 1), () => _run(s, force: force));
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
        'max_tokens': 24000,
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
    await _record(r);
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (j['stop_reason'] == 'refusal') throw 'Claude declined to write this one. Try again later.';
    if (j['stop_reason'] == 'max_tokens') throw 'Claude ran out of room. Try again.';
    final text = (j['content'] as List).cast<Map>().firstWhere((b) => b['type'] == 'text', orElse: () => {})['text'];
    if (text is! String) throw 'Claude sent back an empty reply. Try again.';
    return Brief.fromJson(jsonDecode(text) as Map<String, dynamic>, day: todayKey(), sig: sig);
  }
}

typedef Note = ({String title, String body});

class Finding {
  Finding({
    required this.area,
    required this.status,
    required this.title,
    required this.lacking,
    required this.goingWrong,
    required this.sideEffects,
    required this.affectsYou,
    required this.whyToday,
  });
  final String area, status, title, lacking, goingWrong, sideEffects, affectsYou, whyToday;

  bool get bad => status == 'bad';
  bool get good => status == 'good';

  factory Finding.fromJson(Map j) => Finding(
        area: '${j['area'] ?? ''}',
        status: '${j['status'] ?? 'watch'}',
        title: '${j['title'] ?? ''}',
        lacking: '${j['lacking'] ?? ''}',
        goingWrong: '${j['going_wrong'] ?? ''}',
        sideEffects: '${j['side_effects'] ?? ''}',
        affectsYou: '${j['affects_you'] ?? ''}',
        whyToday: '${j['why_today'] ?? ''}',
      );
  Map<String, dynamic> toJson() => {
        'area': area,
        'status': status,
        'title': title,
        'lacking': lacking,
        'going_wrong': goingWrong,
        'side_effects': sideEffects,
        'affects_you': affectsYou,
        'why_today': whyToday,
      };
}

class CoachAction {
  CoachAction({required this.when, required this.area, required this.title, required this.detail});
  final String when, area, title, detail;
  factory CoachAction.fromJson(Map j) =>
      CoachAction(when: '${j['when'] ?? 'Today'}', area: '${j['area'] ?? ''}', title: '${j['title'] ?? ''}', detail: '${j['detail'] ?? ''}');
  Map<String, dynamic> toJson() => {'when': when, 'area': area, 'title': title, 'detail': detail};
}

class Brief {
  Brief({
    required this.day,
    required this.sig,
    required this.analysis,
    required this.actions,
    required this.days,
  });

  /// The day (todayKey) this brief was written for; days[0] is that day.
  final int day;
  final String sig;
  final List<Finding> analysis;
  final List<CoachAction> actions;
  final List<List<Note>> days;

  /// The three reminders for [d], or null if this brief doesn't cover it.
  List<Note>? remindersFor(int d) {
    final i = d - day;
    return i >= 0 && i < days.length ? days[i] : null;
  }

  bool get isToday => day == todayKey();

  static Note _n(Object? j) {
    final m = (j as Map?) ?? const {};
    final t = m['title'] ?? m['headline'] ?? '';
    return (title: '$t', body: '${m['body'] ?? ''}');
  }

  factory Brief.fromJson(Map<String, dynamic> j, {int? day, String? sig}) => Brief(
        day: day ?? (j['day'] as num).toInt(),
        sig: sig ?? (j['sig'] ?? '') as String,
        analysis: [for (final c in (j['analysis'] as List? ?? const []).cast<Map>()) Finding.fromJson(c)],
        actions: [for (final c in (j['actions'] as List? ?? const []).cast<Map>()) CoachAction.fromJson(c)],
        days: [
          for (final d in (j['days'] as List? ?? const []).cast<Map>()) [_n(d['morning']), _n(d['midday']), _n(d['night'])],
        ],
      );

  Map<String, dynamic> toJson() => {
        'day': day,
        'sig': sig,
        'analysis': [for (final f in analysis) f.toJson()],
        'actions': [for (final a in actions) a.toJson()],
        'days': [
          for (final d in days)
            {
              for (final (i, k) in const ['morning', 'midday', 'night'].indexed) k: {'title': d[i].title, 'body': d[i].body}
            }
        ],
      };
}
