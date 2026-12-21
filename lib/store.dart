import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'body.dart';
import 'models.dart';
import 'coach.dart';
import 'notifications.dart';
import 'nutrition.dart';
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
  static const _kFood = 'food_v1';
  static const _kFoodImports = 'food_imports_v1';
  static const _kActivities = 'activities_v1';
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

  /// Everything eaten, newest last.
  List<FoodItem> food = [];

  /// Workouts and sports (gym, swimming, badminton…), with the kcal they burned.
  List<ActivityItem> activities = [];

  /// Fingerprints of ChatGPT syncs already added (so a link tapped twice isn't double-counted).
  List<String> foodImports = [];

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
    final f = _prefs.getString(_kFood);
    if (f != null) food = _decodeFood(jsonDecode(f));
    foodImports = _prefs.getStringList(_kFoodImports) ?? [];
    final a = _prefs.getString(_kActivities);
    if (a != null) activities = _decodeActivities(jsonDecode(a));
  }

  static List<ActivityItem> _decodeActivities(Object? raw) =>
      [for (final x in raw as List) ActivityItem.fromJson(Map<String, dynamic>.from(x as Map))];

  static List<FoodItem> _decodeFood(Object? raw) =>
      [for (final x in raw as List) FoodItem.fromJson(Map<String, dynamic>.from(x as Map))];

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

  // ---------- food ----------

  List<FoodItem> foodOn(int day) => food.where((f) => f.day == day).toList()..sort((a, b) => a.at.compareTo(b.at));

  /// Calories eaten per day (days with food logged only).
  Map<int, double> get kcalByDay {
    final m = <int, double>{};
    for (final f in food) {
      m[f.day] = (m[f.day] ?? 0) + f.kcal;
    }
    return m;
  }

  List<ActivityItem> activitiesOn(int day) =>
      activities.where((a) => a.day == day).toList()..sort((a, b) => a.at.compareTo(b.at));

  /// Activity kcal burned per day.
  Map<int, double> get burnedByDay {
    final m = <int, double>{};
    for (final a in activities) {
      m[a.day] = (m[a.day] ?? 0) + a.kcal;
    }
    return m;
  }

  /// Today's food budget: plan + activity, balanced over the week.
  ({double kcal, double carried, double burned}) budgetFor(int today) {
    final t = nutritionTargets.kcal;
    if (!settings.weekBalance) {
      final burned = burnedByDay[today] ?? 0;
      return (kcal: t + burned, carried: 0, burned: burned);
    }
    return todayBudget(target: t, kcalByDay: kcalByDay, burnedByDay: burnedByDay, today: today);
  }

  void upsertActivity(ActivityItem a) {
    final i = activities.indexWhere((x) => x.id == a.id);
    if (i >= 0) {
      activities[i] = a;
    } else {
      activities.add(a);
    }
    _save();
  }

  void deleteActivity(String id) {
    activities.removeWhere((a) => a.id == id);
    _save();
  }

  /// Average steps over the last 7 days before today, or null without step data.
  int? get avgSteps7 {
    final t = todayKey();
    final xs = [for (var d = t - 7; d < t; d++) if ((steps[d] ?? 0) > 0) steps[d]!];
    return xs.isEmpty ? null : (xs.reduce((a, b) => a + b) / xs.length).round();
  }

  NutritionTargets get nutritionTargets {
    final st = settings;
    return NutritionTargets(
      kg: weightAt() ?? defaultWeightKg,
      lose: st.goalLose,
      rate: st.goalRate,
      heightCm: st.heightCm,
      age: st.age,
      male: st.male,
      avgSteps: st.stepsLinked ? avgSteps7 : null,
      kcalOverride: st.kcalTarget,
    );
  }

  bool alreadyImported(MealImport m) => foodImports.contains(m.fingerprint);

  /// Adds the meals and activities from a ChatGPT sync. Returns how many entries were added.
  int importMeals(MealImport m, {int? day}) {
    final d = day ?? m.day ?? todayKey();
    final now = DateTime.now().millisecondsSinceEpoch;
    var i = 0;
    for (final f in m.items) {
      food.add(f.copy(id: newId() + (i).toString(), day: d)..at = now + i);
      i++;
    }
    for (final a in m.activities) {
      activities.add(a.copy(id: newId() + (i).toString(), day: d)..at = now + i);
      i++;
    }
    foodImports = [...foodImports.where((x) => x != m.fingerprint), m.fingerprint];
    if (foodImports.length > 300) foodImports = foodImports.sublist(foodImports.length - 300);
    _save();
    return i;
  }

  void upsertFood(FoodItem f) {
    final i = food.indexWhere((x) => x.id == f.id);
    if (i >= 0) {
      food[i] = f;
    } else {
      food.add(f);
    }
    _save();
  }

  void deleteFood(String id) {
    food.removeWhere((f) => f.id == id);
    _save();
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
        'food': [for (final f in food) f.toJson()],
        'activities': [for (final a in activities) a.toJson()],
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
      if (j['food'] is List) food = _decodeFood(j['food']);
      if (j['activities'] is List) activities = _decodeActivities(j['activities']);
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
    food.clear();
    activities.clear();
    foodImports.clear();
    _save();
  }

  // ---------- persistence ----------

  Future<void> _write() async {
    await _prefs.setString(_kHabits, jsonEncode(habits.map((h) => h.toJson()).toList()));
    await _prefs.setString(_kEntries, jsonEncode(_entries.values.map((e) => e.toJson()).toList()));
    await _prefs.setString(_kSettings, jsonEncode(settings.toJson()));
    await _prefs.setString(_kWeights, jsonEncode({for (final e in weights.entries) '${e.key}': e.value}));
    await _prefs.setString(kSteps, encodeSteps(steps));
    await _prefs.setString(_kFood, jsonEncode([for (final f in food) f.toJson()]));
    await _prefs.setStringList(_kFoodImports, foodImports);
    await _prefs.setString(_kActivities, jsonEncode([for (final a in activities) a.toJson()]));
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
