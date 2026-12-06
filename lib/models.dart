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

/// How hard the coach pushes on a mission when it slips.
enum MissionPriority { critical, important, lighter }

extension MissionPriorityLabel on MissionPriority {
  String get label => switch (this) {
        MissionPriority.critical => 'Non-negotiable',
        MissionPriority.important => 'Important',
        MissionPriority.lighter => 'Lighter',
      };
  int get weight => switch (this) {
        MissionPriority.critical => 3,
        MissionPriority.important => 2,
        MissionPriority.lighter => 1,
      };
}

/// Sensible starting priority from a mission's name (gym and doomscrolling hit hardest).
MissionPriority defaultPriority(String name) {
  if (RegExp(r'gym|workout|train|lift|scroll|phone|reels|social', caseSensitive: false).hasMatch(name)) {
    return MissionPriority.critical;
  }
  if (RegExp(r'sleep|bed|rest', caseSensitive: false).hasMatch(name)) return MissionPriority.lighter;
  return MissionPriority.important;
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
    MissionPriority? priority,
  }) : priority = priority ?? defaultPriority(name);

  MissionPriority priority;

  final String id;

  /// "Why this matters to you", quoted back by the coach when this mission slips.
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
        color: (j['color'] as num?)?.toInt() ?? habitPalette[0],
        tags: ((j['tags'] as List?) ?? const []).map((e) => e.toString()).toList(),
        createdDay: (j['createdDay'] as num?)?.toInt() ?? todayKey(),
        why: (j['why'] ?? '') as String,
        priority: MissionPriority.values.where((p) => p.name == j['priority']).firstOrNull,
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
  String petName = 'Ben';
  String alien = 'heatblast';
  bool sound = true;
  bool music = true;
  String? musicTrack; // id of the chosen lobby track (tracks live on the phone)

  Map<String, dynamic> toJson() => {
        'reminderOn': reminderOn,
        'slots': [for (final s in slots) s.toJson()],
        'skipIfLogged': skipIfLogged,
        'unlockAll': unlockAll,
        'petName': petName,
        'alien': alien,
        'sound': sound,
        'music': music,
        'musicTrack': musicTrack,
      };

  static Settings fromJson(Map<String, dynamic> j) => Settings()
    ..reminderOn = (j['reminderOn'] ?? true) as bool
    ..slots = j['slots'] is List && (j['slots'] as List).length == 3
        ? [for (final x in j['slots'] as List) ReminderSlot.fromJson(x as List)]
        : [ReminderSlot(true, 6, 0), ReminderSlot(true, 12, 0), ReminderSlot(true, 22, 0)]
    ..skipIfLogged = (j['skipIfLogged'] ?? true) as bool
    ..unlockAll = (j['unlockAll'] ?? false) as bool
    ..petName = ((j['petName'] ?? 'Ben') as String) == 'Ember' ? 'Ben' : (j['petName'] ?? 'Ben') as String
    ..alien = (j['alien'] ?? 'heatblast') as String
    ..sound = (j['sound'] ?? true) as bool
    ..music = (j['music'] ?? true) as bool
    ..musicTrack = j['musicTrack'] as String?;
}

/// A lobby music track: either bundled with the app ([asset]) or added from the
/// phone ([path], copied into the app's own storage and never uploaded).
class Track {
  Track({required this.id, required this.name, this.path = '', this.asset});
  final String id;
  String name;
  final String path;
  final String? asset; // e.g. 'music/classic_instrumental.ogg'

  bool get builtIn => asset != null;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'path': path};
  static Track fromJson(Map<String, dynamic> j) =>
      Track(id: j['id'] as String, name: (j['name'] ?? 'Track') as String, path: j['path'] as String);
}

/// Lobby tracks that ship with the app. The first one is the default.
final builtInTracks = <Track>[
  Track(id: 'builtin_classic', name: 'Classic Instrumental', asset: 'music/classic_instrumental.ogg'),
  Track(id: 'builtin_tamil', name: 'Title Song (Tamil)', asset: 'music/title_song_tamil.ogg'),
];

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
