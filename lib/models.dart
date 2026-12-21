import 'theme.dart';

// ---------- Dates ----------
// Days are stored as integer keys (days since epoch, local calendar date),
// which keeps math simple and immune to DST.

int dayKey(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

DateTime dayDate(int key) =>
    DateTime.fromMillisecondsSinceEpoch(key * 86400000, isUtc: true);

int todayKey() => dayKey(DateTime.now());

/// Monday of the week containing [day].
int weekStartOf(int day) => day - (dayDate(day).weekday - 1);

const monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const monthLong = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekdayLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

String fmtDay(int key) {
  final d = dayDate(key);
  return '${weekdayShort[d.weekday - 1]}, ${d.day} ${monthShort[d.month - 1]}';
}

String fmtLong(int key) {
  final d = dayDate(key);
  return '${weekdayLong[d.weekday - 1]} · ${d.day} ${monthLong[d.month - 1]}';
}

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

// ---------- Habit ----------

enum HabitKind { build, quit }

/// How hard the coach pushes on a habit when it slips.
enum HabitPriority { critical, important, lighter }

extension HabitPriorityLabel on HabitPriority {
  String get label => switch (this) {
        HabitPriority.critical => 'Non-negotiable',
        HabitPriority.important => 'Important',
        HabitPriority.lighter => 'Lighter',
      };
  int get weight => switch (this) {
        HabitPriority.critical => 3,
        HabitPriority.important => 2,
        HabitPriority.lighter => 1,
      };
}

/// Sensible starting priority from a habit's name (gym and doomscrolling hit hardest).
HabitPriority defaultPriority(String name) {
  if (RegExp(r'gym|workout|train|lift|scroll|phone|reels|social', caseSensitive: false).hasMatch(name)) {
    return HabitPriority.critical;
  }
  if (RegExp(r'sleep|bed|rest', caseSensitive: false).hasMatch(name)) return HabitPriority.lighter;
  return HabitPriority.important;
}

/// One of the three daily accountability reminders.
class ReminderSlot {
  ReminderSlot(this.on, this.hour, this.minute);
  bool on;
  int hour, minute;
  List<Object> toJson() => [on, hour, minute];
  static ReminderSlot fromJson(List j) => ReminderSlot(j[0] as bool, (j[1] as num).toInt(), (j[2] as num).toInt());
}

class Habit {
  Habit({
    required this.id,
    required this.name,
    required this.emoji,
    required this.kind,
    required this.target,
    required this.color,
    required this.tags,
    required this.createdDay,
    this.why = '',
    HabitPriority? priority,
  }) : priority = priority ?? defaultPriority(name);

  HabitPriority priority;

  final String id;

  /// "Why this matters to you", quoted back by the coach when this habit slips.
  String why;
  String name;
  String emoji;
  HabitKind kind;

  /// Successful days wanted per week (1–7). For quit habits a success is a clean day.
  int target;
  int color;

  /// Quick tags offered when logging (e.g. muscle groups for gym).
  List<String> tags;
  int createdDay;

  bool get isQuit => kind == HabitKind.quit;
  String get doneLabel => isQuit ? 'Clean' : 'Done';
  String get missLabel => isQuit ? 'Slipped' : 'Missed';
  String get goalText => target == 7
      ? (isQuit ? 'clean every day' : 'every day')
      : (isQuit ? '$target clean days a week' : '$target days a week');

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'kind': kind.name,
        'target': target,
        'color': color,
        'tags': tags,
        'createdDay': createdDay,
        'why': why,
        'priority': priority.name,
      };

  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        emoji: (j['emoji'] ?? '✨') as String,
        kind: j['kind'] == 'quit' ? HabitKind.quit : HabitKind.build,
        target: ((j['target'] as num?)?.toInt() ?? 7).clamp(1, 7).toInt(),
        color: migrateHabitColor((j['color'] as num?)?.toInt() ?? habitPalette[0]),
        tags: ((j['tags'] as List?) ?? const []).map((e) => e.toString()).toList(),
        createdDay: (j['createdDay'] as num?)?.toInt() ?? todayKey(),
        why: (j['why'] ?? '') as String,
        priority: HabitPriority.values.where((p) => p.name == j['priority']).firstOrNull,
      );

  Habit copy() => Habit.fromJson(toJson());
}

// ---------- Entry (one log per habit per day) ----------

class Entry {
  Entry({
    required this.habitId,
    required this.day,
    required this.done,
    this.note = '',
    List<String>? tags,
  }) : tags = tags ?? [];

  final String habitId;
  final int day;
  bool done;
  String note;
  List<String> tags;

  bool get hasDetails => note.trim().isNotEmpty || tags.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'h': habitId,
        'd': day,
        'ok': done,
        if (note.isNotEmpty) 'n': note,
        if (tags.isNotEmpty) 't': tags,
      };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        habitId: j['h'] as String,
        day: (j['d'] as num).toInt(),
        done: (j['ok'] ?? true) as bool,
        note: (j['n'] ?? '') as String,
        tags: ((j['t'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

// ---------- Settings ----------

class Settings {
  bool reminderOn = true;

  /// Morning brief, midday check, night verdict.
  List<ReminderSlot> slots = [ReminderSlot(true, 6, 0), ReminderSlot(true, 12, 0), ReminderSlot(true, 22, 0)];
  bool skipIfLogged = true;
  bool unlockAll = false;

  /// Your first name, used in greetings and by the coach. Empty = no name.
  /// (Stored as 'petName' so older backups keep working.)
  String petName = '';
  bool sound = true;

  /// Body goal: lose (default) or gain weight at [goalRate] kg a week.
  bool goalLose = true;
  double goalRate = 0.5;
  double? goalTargetKg;
  double? heightCm;

  /// Daily step goal, and whether step sync from Health Connect is turned on.
  int stepGoal = 10000;
  bool stepsLinked = false;

  /// Food: age and sex for the calorie estimate (null = not set), and an optional
  /// fixed daily calorie target that replaces the estimate.
  int? age;
  bool? male;
  int? kcalTarget;

  /// Move today's calories up or down to make up for earlier days this week.
  bool weekBalance = true;

  /// What to call you in copy: your name, or a neutral fallback.
  String get displayName => petName.trim().isEmpty ? 'there' : petName.trim();

  Map<String, dynamic> toJson() => {
        'reminderOn': reminderOn,
        'slots': [for (final s in slots) s.toJson()],
        'skipIfLogged': skipIfLogged,
        'unlockAll': unlockAll,
        'petName': petName,
        'sound': sound,
        'goalLose': goalLose,
        'goalRate': goalRate,
        if (goalTargetKg != null) 'goalTargetKg': goalTargetKg,
        if (heightCm != null) 'heightCm': heightCm,
        'stepGoal': stepGoal,
        'stepsLinked': stepsLinked,
        if (age != null) 'age': age,
        if (male != null) 'male': male,
        if (kcalTarget != null) 'kcalTarget': kcalTarget,
        'weekBalance': weekBalance,
      };

  /// Older versions stored a companion name that defaulted to "Ben" (or "Ember");
  /// those defaults are treated as "no name set". Unknown keys are ignored.
  static Settings fromJson(Map<String, dynamic> j) {
    final name = (j['petName'] ?? '').toString().trim();
    return Settings()
      ..reminderOn = (j['reminderOn'] ?? true) as bool
      ..slots = j['slots'] is List && (j['slots'] as List).length == 3
          ? [for (final x in j['slots'] as List) ReminderSlot.fromJson(x as List)]
          : [ReminderSlot(true, 6, 0), ReminderSlot(true, 12, 0), ReminderSlot(true, 22, 0)]
      ..skipIfLogged = (j['skipIfLogged'] ?? true) as bool
      ..unlockAll = (j['unlockAll'] ?? false) as bool
      ..petName = (name == 'Ben' || name == 'Ember') ? '' : name
      ..sound = (j['sound'] ?? true) as bool
      ..goalLose = (j['goalLose'] ?? true) as bool
      ..goalRate = ((j['goalRate'] as num?)?.toDouble() ?? 0.5).clamp(0.1, 1.5).toDouble()
      ..goalTargetKg = (j['goalTargetKg'] as num?)?.toDouble()
      ..heightCm = (j['heightCm'] as num?)?.toDouble()
      ..stepGoal = ((j['stepGoal'] as num?)?.toInt() ?? 10000).clamp(1000, 50000).toInt()
      ..stepsLinked = (j['stepsLinked'] ?? false) as bool
      ..age = (j['age'] as num?)?.toInt()
      ..male = j['male'] as bool?
      ..kcalTarget = (j['kcalTarget'] as num?)?.toInt()
      ..weekBalance = (j['weekBalance'] ?? true) as bool;
  }
}

List<Habit> defaultHabits() {
  final t = todayKey();
  return [
    Habit(
      id: 'sugar',
      name: 'No sugar',
      emoji: '🍬',
      kind: HabitKind.quit,
      target: 6,
      color: habitPalette[2],
      tags: [],
      createdDay: t,
    ),
    Habit(
      id: 'gym',
      name: 'Gym',
      emoji: '🏋️',
      kind: HabitKind.build,
      target: 4,
      color: habitPalette[0],
      tags: ['Chest', 'Back', 'Shoulders', 'Biceps', 'Triceps', 'Legs', 'Core', 'Cardio'],
      createdDay: t,
    ),
    Habit(
      id: 'sleep',
      name: 'Sleep well',
      emoji: '🌙',
      kind: HabitKind.build,
      target: 7,
      color: habitPalette[1],
      tags: ['7h+', '8h+', 'In bed by 12', 'No screens', 'Woke rested'],
      createdDay: t,
    ),
    Habit(
      id: 'quit',
      name: 'No doomscrolling',
      emoji: '📵',
      kind: HabitKind.quit,
      target: 7,
      color: habitPalette[3],
      tags: [],
      createdDay: t,
    ),
    Habit(
      id: 'eat',
      name: 'Eat clean',
      emoji: '🥗',
      kind: HabitKind.build,
      target: 7,
      color: habitPalette[4],
      tags: ['Under calories', 'High protein', 'Home cooked', 'No junk'],
      createdDay: t,
    ),
  ];
}
