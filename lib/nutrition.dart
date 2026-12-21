import 'dart:math' as math;

import 'body.dart';
import 'models.dart';

/// Food logging: what you ate, daily targets, and reading meals that ChatGPT
/// hands over (a sync link or a copied table). Pure functions, no Flutter.
///
/// Sugar rule: only added sugar counts (table sugar, syrups, honey added to food,
/// sweets, soft drinks, sweeteners in packaged food). Natural sugar in whole fruit,
/// milk and vegetables is not counted.

class FoodItem {
  FoodItem({
    String? id,
    required this.day,
    int? at,
    required this.name,
    this.qty = '',
    this.kcal = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
    this.fiber = 0,
    this.addedSugar = 0,
    this.source = 'manual',
  })  : id = id ?? newId(),
        at = at ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  int day;
  int at;
  String name;
  String qty;
  double kcal, protein, carbs, fat, fiber, addedSugar;

  /// 'chatgpt' or 'manual'.
  String source;

  FoodItem copy({String? id, int? day}) => FoodItem(
        id: id ?? this.id,
        day: day ?? this.day,
        at: at,
        name: name,
        qty: qty,
        kcal: kcal,
        protein: protein,
        carbs: carbs,
        fat: fat,
        fiber: fiber,
        addedSugar: addedSugar,
        source: source,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'day': day,
        'at': at,
        'name': name,
        if (qty.isNotEmpty) 'qty': qty,
        'kcal': _r1(kcal),
        'p': _r1(protein),
        'c': _r1(carbs),
        'f': _r1(fat),
        'fb': _r1(fiber),
        'as': _r1(addedSugar),
        'src': source,
      };

  static FoodItem fromJson(Map<String, dynamic> j) {
    double n(String k) => (j[k] as num?)?.toDouble() ?? 0;
    return FoodItem(
      id: j['id'] as String?,
      day: (j['day'] as num).toInt(),
      at: (j['at'] as num?)?.toInt(),
      name: (j['name'] ?? '').toString(),
      qty: (j['qty'] ?? '').toString(),
      kcal: n('kcal'),
      protein: n('p'),
      carbs: n('c'),
      fat: n('f'),
      fiber: n('fb'),
      addedSugar: n('as'),
      source: (j['src'] ?? 'manual').toString(),
    );
  }
}

double _r1(double v) => (v * 10).round() / 10;

/// Totals for a set of food items.
class Totals {
  double kcal = 0, protein = 0, carbs = 0, fat = 0, fiber = 0, addedSugar = 0;
  int count = 0;

  Totals.of(Iterable<FoodItem> items) {
    for (final f in items) {
      kcal += f.kcal;
      protein += f.protein;
      carbs += f.carbs;
      fat += f.fat;
      fiber += f.fiber;
      addedSugar += f.addedSugar;
      count++;
    }
  }

  bool get isEmpty => count == 0;
}

/// A workout or sport: swimming, badminton, football, gym… [kcal] is the burn on
/// top of resting (what the session added), so it can go straight onto the day's budget.
class ActivityItem {
  ActivityItem({
    String? id,
    required this.day,
    int? at,
    required this.name,
    this.minutes = 0,
    this.kcal = 0,
    this.source = 'manual',
  })  : id = id ?? newId(),
        at = at ?? DateTime.now().millisecondsSinceEpoch;

  final String id;
  int day;
  int at;
  String name;
  int minutes;
  double kcal;
  String source;

  ActivityItem copy({String? id, int? day}) =>
      ActivityItem(id: id ?? this.id, day: day ?? this.day, at: at, name: name, minutes: minutes, kcal: kcal, source: source);

  Map<String, dynamic> toJson() => {'id': id, 'day': day, 'at': at, 'name': name, 'min': minutes, 'kcal': kcal.round(), 'src': source};

  static ActivityItem fromJson(Map<String, dynamic> j) => ActivityItem(
        id: j['id'] as String?,
        day: (j['day'] as num).toInt(),
        at: (j['at'] as num?)?.toInt(),
        name: (j['name'] ?? '').toString(),
        minutes: (j['min'] as num?)?.toInt() ?? 0,
        kcal: (j['kcal'] as num?)?.toDouble() ?? 0,
        source: (j['src'] ?? 'manual').toString(),
      );
}

/// Typical MET values (Compendium of Physical Activities) for quick manual entry.
const activityMets = <(String, double)>[
  ('Gym (weights)', 5.0),
  ('Swimming', 7.0),
  ('Badminton', 5.5),
  ('Football', 7.0),
  ('Cricket', 4.8),
  ('Basketball', 6.5),
  ('Tennis', 7.3),
  ('Table tennis', 4.0),
  ('Running', 9.8),
  ('Cycling', 7.5),
  ('Brisk walk', 4.3),
  ('Hiking', 6.0),
  ('Yoga', 2.5),
  ('HIIT', 8.0),
  ('Dancing', 5.0),
];

/// kcal a session adds above resting: (MET − 1) × kg × hours.
double activityKcal(double met, int minutes, double kg) => math.max(0, met - 1) * kg * minutes / 60;

// ---------------- targets ----------------

const defaultHeightCm = 170.0;
const defaultAge = 30;
const addedSugarLimitG = 25.0; // WHO: under about 25 g of added sugar a day
const fiberTargetG = 30.0;

/// Resting burn (Mifflin-St Jeor). [male] null = halfway between the two formulas.
double bmr({required double kg, double? heightCm, int? age, bool? male}) {
  final h = heightCm != null && heightCm > 100 ? heightCm : defaultHeightCm;
  final a = age ?? defaultAge;
  final sexTerm = male == null ? -78.0 : (male ? 5.0 : -161.0);
  return 10 * kg + 6.25 * h - 5 * a + sexTerm;
}

/// Your daily numbers: what you burn, what to eat for your weight goal, and protein.
class NutritionTargets {
  NutritionTargets({
    required this.kg,
    required this.lose,
    required this.rate,
    double? heightCm,
    int? age,
    bool? male,
    int? avgSteps,
    int? kcalOverride,
  }) {
    rest = bmr(kg: kg, heightCm: heightCm, age: age, male: male);
    // Everyday life on top of rest (x1.2), plus walking from your step average.
    // Without step data, assume a lightly active day (x1.4).
    walking = avgSteps == null ? null : stepKcal(avgSteps, kg, heightCm: heightCm);
    maintenance = walking == null ? rest * 1.4 : rest * 1.2 + walking!;
    final dailyChange = rate * kcalPerKg / 7; // 0.5 kg/wk ≈ 550 kcal/day
    final planned = lose ? maintenance - dailyChange : maintenance + dailyChange;
    // Never plan to eat below your resting burn or 1,200 kcal.
    final floor = math.max(rest, 1200.0);
    floored = planned < floor;
    custom = kcalOverride != null;
    kcal = kcalOverride?.toDouble() ?? math.max(planned, floor);
    protein = (kg * 1.8 / 5).round() * 5.0;
  }

  final double kg;
  final bool lose;
  final double rate;
  late final double rest, maintenance, kcal, protein;
  late final int? walking;
  late final bool floored, custom;
  double get addedSugarLimit => addedSugarLimitG;
  double get fiber => fiberTargetG;
}

/// How much to eat today so the week still lands on plan: the daily target plus
/// today's activity burn, moved by what earlier days this week went over or under
/// their own target plus burn (days with no food logged count as on plan). The
/// carry-over is capped at ±25% of the target.
({double kcal, double carried, double burned}) todayBudget({
  required double target,
  required Map<int, double> kcalByDay,
  required int today,
  Map<int, double> burnedByDay = const {},
}) {
  var carried = 0.0;
  for (var d = weekStartOf(today); d < today; d++) {
    final k = kcalByDay[d];
    if (k != null && k > 0) carried += k - target - (burnedByDay[d] ?? 0);
  }
  final daysLeft = 7 - (today - weekStartOf(today)); // today included
  var adj = -carried / daysLeft;
  adj = adj.clamp(-target * 0.25, target * 0.25).toDouble();
  final burned = burnedByDay[today] ?? 0;
  return (kcal: target + burned + adj, carried: carried, burned: burned);
}

/// Average daily kcal over the [days] days before [today] that have any food
/// logged, and how many such days there were.
({double? avg, int days}) averageKcal(Map<int, double> kcalByDay, int today, {int days = 7}) {
  var n = 0;
  var sum = 0.0;
  for (var d = today - days; d < today; d++) {
    final k = kcalByDay[d];
    if (k != null && k > 0) {
      n++;
      sum += k;
    }
  }
  return (avg: n == 0 ? null : sum / n, days: n);
}

String fmtKcal(num v) => fmtSteps(v.round());

String fmtG(num v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
}

// ---------------- reading ChatGPT output ----------------

/// Meals and activities read from ChatGPT: the day they're for (null = today).
class MealImport {
  MealImport(this.items, {this.day, this.activities = const []});
  final List<FoodItem> items;
  final List<ActivityItem> activities;
  final int? day;

  bool get isEmpty => items.isEmpty && activities.isEmpty;

  /// Stable fingerprint, so the same sync isn't added twice.
  String get fingerprint {
    final b = StringBuffer('${day ?? ''}');
    for (final f in items) {
      b.write('|${f.name.toLowerCase()}~${f.qty.toLowerCase()}~${f.kcal.round()}~${f.protein.round()}');
    }
    for (final a in activities) {
      b.write('|a:${a.name.toLowerCase()}~${a.minutes}~${a.kcal.round()}');
    }
    var h = 0x811c9dc5;
    for (final c in b.toString().codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(36);
  }
}

final _dateRe = RegExp(r'(\d{4})-(\d{1,2})-(\d{1,2})');

int? _parseDate(String? s) {
  if (s == null) return null;
  final m = _dateRe.firstMatch(s);
  if (m == null) return null;
  final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
  if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
  return dayKey(DateTime(y, mo, d));
}

double _num(String s) {
  final m = RegExp(r'-?\d+(?:[.,]\d+)?').firstMatch(s.replaceAll(RegExp(r'(?<=\d),(?=\d{3}\b)'), ''));
  if (m == null) return 0;
  final v = double.tryParse(m[0]!.replaceAll(',', '.')) ?? 0;
  return v < 0 ? 0 : v;
}

String _decode(String s) {
  try {
    return Uri.decodeQueryComponent(s);
  } catch (_) {
    return s.replaceAll('+', ' ');
  }
}

/// Reads meals from text ChatGPT produced. Understands, in this order:
///  1. a Hero Time sync link (…/sync?d=YYYY-MM-DD&m=name~qty~kcal~protein~carbs~fat~fiber~addedSugar;…)
///  2. a markdown table with a food column and nutrient columns (a copied reply).
/// Returns null when nothing usable is found.
MealImport? parseMeals(String text) => _fromLink(text) ?? _fromTable(text);

List<List<String>> _linkRows(String? v) => [
      for (final raw in (v ?? '').split(RegExp(r';|%3B|%3b')))
        if (raw.trim().isNotEmpty) raw.split(RegExp(r'~|%7E|%7e')).map(_decode).map((s) => s.trim()).toList(),
    ];

MealImport? _fromLink(String text) {
  final m = RegExp(r'[?&#]m=([^\s&#)\]"<>]*)').firstMatch(text);
  final a = RegExp(r'[?&#]a=([^\s&#)\]"<>]*)').firstMatch(text);
  if (m == null && a == null) return null;
  final d = RegExp(r'[?&#]d=([0-9-]+)').firstMatch(text);
  final day = _parseDate(d?[1]);
  final acts = <ActivityItem>[
    for (final p in _linkRows(a?[1]))
      if (p.isNotEmpty && p[0].isNotEmpty)
        ActivityItem(
          day: day ?? todayKey(),
          name: p[0],
          minutes: p.length > 1 ? _num(p[1]).round() : 0,
          kcal: p.length > 2 ? _num(p[2]) : 0,
          source: 'chatgpt',
        ),
  ];
  final items = <FoodItem>[];
  for (final raw in (m?[1] ?? '').split(RegExp(r';|%3B|%3b'))) {
    if (raw.trim().isEmpty) continue;
    final parts = raw.split(RegExp(r'~|%7E|%7e')).map(_decode).map((s) => s.trim()).toList();
    if (parts.isEmpty || parts[0].isEmpty) continue;
    double at(int i) => i < parts.length ? _num(parts[i]) : 0;
    items.add(FoodItem(
      day: day ?? todayKey(),
      name: parts[0],
      qty: parts.length > 1 ? parts[1] : '',
      kcal: at(2),
      protein: at(3),
      carbs: at(4),
      fat: at(5),
      fiber: at(6),
      addedSugar: at(7),
      source: 'chatgpt',
    ));
  }
  final out = MealImport(items, day: day, activities: acts);
  return out.isEmpty ? null : out;
}

enum _Col { name, qty, kcal, protein, carbs, fat, fiber, addedSugar, activity, minutes }

_Col? _colFor(String header) {
  final h = header.toLowerCase().replaceAll(RegExp(r'[*_`]'), '').trim();
  if (h.isEmpty) return null;
  if (h.contains('sugar')) {
    // Only added / artificial sugar counts; a plain or natural sugar column is ignored.
    if (h.contains('natural') || h.contains('total')) return null;
    if (h.contains('added') || h.contains('artificial') || h.contains('free')) return _Col.addedSugar;
    return null;
  }
  if (RegExp(r'activity|exercise|sport|workout').hasMatch(h)) return _Col.activity;
  if (RegExp(r'duration|minutes|\bmin\b|time').hasMatch(h)) return _Col.minutes;
  if (h.contains('burn')) return _Col.kcal;
  if (h.contains('protein')) return _Col.protein;
  if (h.contains('carb')) return _Col.carbs;
  if (h.contains('fib')) return _Col.fiber;
  if (h.contains('fat')) return h.contains('sat') || h.contains('trans') ? null : _Col.fat;
  if (h.contains('kcal') || h.contains('calor') || h.contains('energy')) return _Col.kcal;
  if (RegExp(r'amount|qty|quantity|portion|serving|weight|size').hasMatch(h)) return _Col.qty;
  if (RegExp(r'food|item|dish|meal|what|name|ingredient').hasMatch(h)) return _Col.name;
  return null;
}

List<String> _cells(String line) {
  var l = line.trim();
  if (l.startsWith('|')) l = l.substring(1);
  if (l.endsWith('|')) l = l.substring(0, l.length - 1);
  return l.split('|').map((c) => c.trim()).toList();
}

MealImport? _fromTable(String text) {
  final lines = text.split(RegExp(r'\r?\n'));
  int? day;
  for (final l in lines) {
    if (RegExp(r'^\W*date\b', caseSensitive: false).hasMatch(l.trim())) {
      day = _parseDate(l);
      if (day != null) break;
    }
  }
  final d = day ?? todayKey();
  Map<_Col, int>? cols;
  var isActivity = false;
  final items = <FoodItem>[];
  final acts = <ActivityItem>[];
  final totalRe = RegExp(r'^(total|sum|daily total|grand total)\b', caseSensitive: false);
  for (final line in lines) {
    if (!line.contains('|')) {
      cols = null; // a new table starts after a non-table line
      continue;
    }
    final cells = _cells(line);
    if (cells.every((c) => RegExp(r'^:?-{2,}:?$').hasMatch(c) || c.isEmpty)) continue;
    if (cols == null) {
      final found = <_Col, int>{};
      for (var i = 0; i < cells.length; i++) {
        final c = _colFor(cells[i]);
        if (c != null && !found.containsKey(c)) found[c] = i;
      }
      if (found.containsKey(_Col.kcal) && found.containsKey(_Col.activity)) {
        cols = found;
        isActivity = true;
      } else if (found.containsKey(_Col.kcal) && (found.containsKey(_Col.name) || found.containsKey(_Col.qty))) {
        cols = found;
        cols.putIfAbsent(_Col.name, () => 0);
        isActivity = false;
      }
      continue;
    }
    String cell(_Col c) {
      final i = cols![c];
      return i == null || i >= cells.length ? '' : cells[i].replaceAll(RegExp(r'[*_`]'), '').trim();
    }

    if (isActivity) {
      final name = cell(_Col.activity);
      if (name.isEmpty || totalRe.hasMatch(name)) continue;
      acts.add(ActivityItem(
        day: d,
        name: name,
        minutes: _num(cell(_Col.minutes)).round(),
        kcal: _num(cell(_Col.kcal)),
        source: 'chatgpt',
      ));
      continue;
    }
    final name = cell(_Col.name);
    if (name.isEmpty || totalRe.hasMatch(name)) continue;
    items.add(FoodItem(
      day: d,
      name: name,
      qty: cell(_Col.qty),
      kcal: _num(cell(_Col.kcal)),
      protein: _num(cell(_Col.protein)),
      carbs: _num(cell(_Col.carbs)),
      fat: _num(cell(_Col.fat)),
      fiber: _num(cell(_Col.fiber)),
      addedSugar: _num(cell(_Col.addedSugar)),
      source: 'chatgpt',
    ));
  }
  final out = MealImport(items, day: day, activities: acts);
  return out.isEmpty ? null : out;
}

/// The instructions to paste into the ChatGPT project, so its replies come with a
/// table and a "Sync to Hero Time" link the app understands.
const chatGptInstructions = r'''You are my food and activity logger for my Hero Time app. I usually dictate, so expect typos and rough amounts.

FOOD
When I tell you what I ate:
1. Estimate each food's nutrition from the amount and how it was cooked. If I give no amount, assume a normal Indian home portion and say what you assumed. Count oil, ghee and butter used in cooking. Only ask a question if a guess would be badly off.
2. Reply with a markdown table, one row per food, with exactly these columns, then a Total row:
| Food | Amount | Calories (kcal) | Protein (g) | Carbs (g) | Fat (g) | Fiber (g) | Added sugar (g) |
3. "Added sugar" counts only sugar that was added or processed in: table sugar, jaggery, honey or syrup added to food or drinks, sweets, desserts, soft drinks, juices and sweetened packaged food. Natural sugar in whole fruit, milk, curd and vegetables is NOT added sugar and counts as 0.

ACTIVITY
When I tell you about exercise or sport (gym, swimming, badminton, football, cricket, running, cycling…):
4. Estimate the calories it burned ABOVE resting, as (MET − 1) × my weight in kg × hours. Use standard MET values from the Compendium of Physical Activities, adjusted for how hard I say it was. If you don't know my weight, use my last stated weight, or 75 kg and say so. Don't count ordinary walking (my phone counts steps).
5. Reply with a markdown table:
| Activity | Duration (min) | Calories burned (kcal) |

SYNC LINK
6. Under the table(s) put one link on its own line, exactly in this form:
[Sync to Hero Time](https://jeevansuresh.github.io/Hero-Time/sync/?d=YYYY-MM-DD&m=FOODS&a=ACTIVITIES)
- d is the date it happened (today unless I say otherwise, like "yesterday").
- FOODS is every food row (not the Total) as name~amount~kcal~protein~carbs~fat~fiber~addedSugar, rows separated by ; (semicolon).
- ACTIVITIES is every activity as name~minutes~kcal, separated by ;
- Leave out m= or a= when there is nothing of that kind.
- Numbers only, no units, whole numbers (one decimal is fine for small values).
- Replace every space with + and never use ~ ; & # ( ) ] or quotes inside a name or amount.
Example: [Sync to Hero Time](https://jeevansuresh.github.io/Hero-Time/sync/?d=2026-12-21&m=White+rice~200+g+cooked~260~5~57~0~1~0;Chicken+curry~250+g~390~45~8~19~2~0&a=Badminton~60~330)

OTHER
7. If I correct something ("it was 300 g", "remove the coke"), send the full corrected table and a new link for that whole message.
8. If I say "yes", "sync" or "log it", just repeat the link so I can tap it.
9. Keep everything else to one or two short lines. No lectures.
''';
