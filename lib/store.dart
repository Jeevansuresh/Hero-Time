import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'body.dart';
import 'models.dart';
import 'coach.dart';
import 'notifications.dart';
import 'sfx.dart';
import 'stats.dart';

/// Single source of truth. Everything is persisted locally as JSON.
class AppStore extends ChangeNotifier {
  static const _kHabits = 'habits_v1';
  static const _kEntries = 'entries_v1';
  static const _kSettings = 'settings_v1';
  static const kSteps = 'steps_v1';
  static const kStepsSyncedAt = 'steps_synced_at';
  static const _kWeights = 'weights_v1';
  late SharedPreferences _prefs;
  List<Habit> habits = [];
  final Map<String, Entry> _entries = {};
  Settings settings = Settings();

  /// Daily step totals from Health Connect, by day key.
  Map<int, int> steps = {};

  /// When steps were last synced (null = never).
  DateTime? stepsSyncedAt;

  /// Logged body weight in kg, by day key (one per day).
  Map<int, double> weights = {};

  /// Called when the level rises after a change (old, new). Set by the app shell.
  void Function(int from, int to)? onLevelUp;
  int? _lastLevel;

  static String _key(String habitId, int day) => '$habitId|$day';

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final h = _prefs.getString(_kHabits);
    if (h == null) {
      habits = defaultHabits();
      await _write();
    } else {
      habits = (jsonDecode(h) as List).map((e) => Habit.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    }
    final e = _prefs.getString(_kEntries);
    if (e != null) {
      for (final x in jsonDecode(e) as List) {
        final en = Entry.fromJson(Map<String, dynamic>.from(x as Map));
        _entries[_key(en.habitId, en.day)] = en;
      }
    }
    final s = _prefs.getString(_kSettings);
    if (s != null) settings = Settings.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
    Sfx.enabled = settings.sound;
    _lastLevel = progressOf(this).level;
    _readSteps();
    final w = _prefs.getString(_kWeights);
    if (w != null) {
      weights = {
        for (final e in (jsonDecode(w) as Map).entries) int.parse('${e.key}'): (e.value as num).toDouble(),
      };
    }
  }

  void _readSteps() {
    final st = _prefs.getString(kSteps);
    steps = st == null ? {} : decodeSteps(st);
    final at = _prefs.getInt(kStepsSyncedAt);
    stepsSyncedAt = at == null ? null : DateTime.fromMillisecondsSinceEpoch(at);
  }

  /// Picks up steps the nightly background sync wrote while the app was closed.
  Future<void> reloadSteps() async {
    await _prefs.reload();
    _readSteps();
    notifyListeners();
  }

  // ---------- reads ----------

  Habit? habitById(String id) {
    for (final h in habits) {
      if (h.id == id) return h;
    }
    return null;
  }

  Entry? entry(String habitId, int day) => _entries[_key(habitId, day)];
  bool isDone(String habitId, int day) => _entries[_key(habitId, day)]?.done ?? false;
  Iterable<Entry> entriesFor(String habitId) => _entries.values.where((e) => e.habitId == habitId);
  Set<int> doneDays(String habitId) => {
        for (final e in _entries.values)
          if (e.habitId == habitId && e.done) e.day
      };

  bool get allLoggedToday {
    final t = todayKey();
    return habits.isNotEmpty && habits.every((h) => entry(h.id, t) != null);
  }

  List<Habit> get pendingToday {
    final t = todayKey();
    return habits.where((h) => entry(h.id, t) == null).toList();
  }

  // ---------- writes ----------

  void setEntry(Entry e) {
    _entries[_key(e.habitId, e.day)] = e;
    _save();
  }

  void clearEntry(String habitId, int day) {
    _entries.remove(_key(habitId, day));
    _save();
  }

  /// Tick (done = true) or cross (done = false) a day. Tapping the answer that's
  /// already set clears the day, unless it has a note or tags (those are kept and
  /// the day stays as it is; the log sheet's Clear button removes them).
  /// Returns the day's state afterwards: true done, false missed, null unlogged.
  bool? mark(Habit h, int day, bool done) {
    final cur = entry(h.id, day);
    if (cur == null) {
      setEntry(Entry(habitId: h.id, day: day, done: done));
      return done;
    }
    if (cur.done != done) {
      cur.done = done;
      _save();
      return done;
    }
    if (cur.hasDetails) return done;
    clearEntry(h.id, day);
    return null;
  }

  void upsertHabit(Habit h) {
    final i = habits.indexWhere((x) => x.id == h.id);
    if (i >= 0) {
      habits[i] = h;
    } else {
      habits.add(h);
    }
    _save();
  }

  void deleteHabit(String id) {
    habits.removeWhere((h) => h.id == id);
    _entries.removeWhere((k, e) => e.habitId == id);
    _save();
  }

  void reorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final h = habits.removeAt(oldIndex);
    habits.insert(newIndex, h);
    _save();
  }

  // ---------- body ----------

  /// Merges synced step totals (only days that changed are written).
  void mergeSteps(Map<int, int> fresh) {
    var changed = false;
    fresh.forEach((d, n) {
      if (steps[d] != n) {
        steps[d] = n;
        changed = true;
      }
    });
    stepsSyncedAt = DateTime.now();
    _prefs.setInt(kStepsSyncedAt, stepsSyncedAt!.millisecondsSinceEpoch);
    if (changed) {
      _prefs.setString(kSteps, encodeSteps(steps));
      _save(writeAll: false);
    } else {
      notifyListeners();
    }
  }

  static Map<int, int> decodeSteps(String raw) =>
      {for (final e in (jsonDecode(raw) as Map).entries) int.parse('${e.key}'): (e.value as num).toInt()};

  static String encodeSteps(Map<int, int> m) => jsonEncode({for (final e in m.entries) '${e.key}': e.value});

  void logWeight(int day, double kg) {
    weights[day] = (kg * 10).round() / 10;
    _save();
  }

  void deleteWeight(int day) {
    weights.remove(day);
    _save();
  }

  /// Latest logged weight on or before [day] (today by default).
  double? weightAt([int? day]) {
    final d = day ?? todayKey();
    double? best;
    int? at;
    weights.forEach((k, v) {
      if (k <= d && (at == null || k > at!)) {
        at = k;
        best = v;
      }
    });
    return best;
  }

  /// Days any gym / training habit was marked done.
  Set<int> get gymDays {
    final ids = {for (final h in habits) if (isGymHabit(h)) h.id};
    return {
      for (final e in _entries.values)
        if (e.done && ids.contains(e.habitId)) e.day
    };
  }

  void updateSettings(void Function(Settings s) change) {
    change(settings);
    _save();
  }

  /// Called when the app comes back to the foreground (date may have changed).
  void refresh() {
    notifyListeners();
    Reminders.reschedule(this);
    Coach.refresh(this);
  }

  // ---------- backup ----------

  String exportJson() => const JsonEncoder.withIndent(' ').convert({
        'app': 'ember',
        'v': 1,
        'habits': habits.map((h) => h.toJson()).toList(),
        'entries': _entries.values.map((e) => e.toJson()).toList(),
        'settings': settings.toJson(),
        'weights': {for (final e in weights.entries) '${e.key}': e.value},
        'steps': {for (final e in steps.entries) '${e.key}': e.value},
      });

  bool importJson(String raw) {
    try {
      final j = Map<String, dynamic>.from(jsonDecode(raw.trim()) as Map);
      final hs = (j['habits'] as List).map((e) => Habit.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      final es = (j['entries'] as List).map((e) => Entry.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      habits = hs;
      _entries
        ..clear()
        ..addEntries(es.map((e) => MapEntry(_key(e.habitId, e.day), e)));
      if (j['settings'] is Map) settings = Settings.fromJson(Map<String, dynamic>.from(j['settings'] as Map));
      if (j['weights'] is Map) {
        weights = {
          for (final e in (j['weights'] as Map).entries) int.parse('${e.key}'): (e.value as num).toDouble(),
        };
      }
      if (j['steps'] is Map) {
        steps = {for (final e in (j['steps'] as Map).entries) int.parse('${e.key}'): (e.value as num).toInt()};
      }
      _save();
      return true;
    } catch (_) {
      return false;
    }
  }

  void resetAll() {
    habits = defaultHabits();
    _entries.clear();
    settings = Settings();
    weights.clear();
    steps.clear();
    _save();
  }

  // ---------- persistence ----------

  Future<void> _write() async {
    await _prefs.setString(_kHabits, jsonEncode(habits.map((h) => h.toJson()).toList()));
    await _prefs.setString(_kEntries, jsonEncode(_entries.values.map((e) => e.toJson()).toList()));
    await _prefs.setString(_kSettings, jsonEncode(settings.toJson()));
    await _prefs.setString(_kWeights, jsonEncode({for (final e in weights.entries) '${e.key}': e.value}));
    await _prefs.setString(kSteps, encodeSteps(steps));
  }

  void _save({bool writeAll = true}) {
    Sfx.enabled = settings.sound;
    final lv = progressOf(this).level;
    final prev = _lastLevel;
    _lastLevel = lv;
    if (prev != null && lv > prev) onLevelUp?.call(prev, lv);
    notifyListeners();
    if (writeAll) _write();
    Reminders.reschedule(this);
    // Claude rewrites only when the app is opened (see main.dart and refresh()).
  }
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child}) : super(notifier: store);

  /// Use in build methods (rebuilds on change).
  static AppStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// Use in callbacks / initState (no rebuild dependency).
  static AppStore read(BuildContext context) => context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
