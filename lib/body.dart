import 'dart:math' as math;

import 'models.dart';

/// Body maths: weight trend against your goal, step calories, and how steps and
/// gym sessions line up with what the scale does. Pure functions, no Flutter.

/// About 7,700 kcal per kg of body fat.
const kcalPerKg = 7700.0;

/// Weight used for calorie estimates before anything is logged.
const defaultWeightKg = 70.0;

final _gymPattern = RegExp(r'gym|workout|train|lift|exercise|sport', caseSensitive: false);

/// True for habits that count as a gym / training session.
bool isGymHabit(Habit h) => !h.isQuit && _gymPattern.hasMatch(h.name);

/// Approximate kcal burned walking [steps]: about 0.6 kcal per kg per km, with a
/// stride of 41.5% of height (0.75 m when height isn't set).
int stepKcal(int steps, double weightKg, {double? heightCm}) {
  final strideM = heightCm != null && heightCm > 100 ? heightCm * 0.00415 : 0.75;
  return (steps * strideM / 1000 * weightKg * 0.6).round();
}

String fmtSteps(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

String fmtKg(double kg, {bool sign = false}) {
  final v = (kg * 10).round() / 10;
  final t = v.abs().toStringAsFixed(1);
  if (!sign) return v < 0 ? '-$t' : t;
  return v > 0 ? '+$t' : (v < 0 ? '−$t' : '0.0');
}

/// The weight logged on or most recently before [day].
double? weightOn(Map<int, double> w, int day) {
  double? best;
  int? at;
  for (final e in w.entries) {
    if (e.key <= day && (at == null || e.key > at)) {
      at = e.key;
      best = e.value;
    }
  }
  return best;
}

/// Least-squares slope in kg per day over the points from [from] to [to].
/// Null with fewer than 2 points or less than 4 days between first and last.
double? slopePerDay(Map<int, double> w, int from, int to) {
  final pts = w.entries.where((e) => e.key >= from && e.key <= to).toList();
  if (pts.length < 2) return null;
  final xs = pts.map((e) => e.key.toDouble()).toList();
  if (xs.reduce(math.max) - xs.reduce(math.min) < 4) return null;
  final ys = pts.map((e) => e.value).toList();
  final mx = xs.reduce((a, b) => a + b) / xs.length;
  final my = ys.reduce((a, b) => a + b) / ys.length;
  var num = 0.0, den = 0.0;
  for (var i = 0; i < xs.length; i++) {
    num += (xs[i] - mx) * (ys[i] - my);
    den += (xs[i] - mx) * (xs[i] - mx);
  }
  return den == 0 ? null : num / den;
}

enum Pace { ahead, onTrack, behind, wrongWay, unknown }

/// Where your weight stands against the goal.
class WeightReport {
  WeightReport(this.weights, {required this.lose, required this.rate, this.targetKg, int? today})
      : today = today ?? todayKey() {
    final days = weights.keys.toList()..sort();
    if (days.isEmpty) return;
    firstDay = days.first;
    lastDay = days.last;
    first = weights[firstDay];
    latest = weights[lastDay];
    final w7 = weightOn(weights, this.today - 7);
    final w30 = weightOn(weights, this.today - 30);
    if (w7 != null && firstDay! <= this.today - 7) change7 = latest! - w7;
    if (w30 != null && firstDay! <= this.today - 30) change30 = latest! - w30;
    // Trend over the last 4 weeks, falling back to everything logged.
    var s = slopePerDay(weights, this.today - 28, this.today);
    s ??= slopePerDay(weights, firstDay!, this.today);
    if (s != null) perWeek = s * 7;
    if (perWeek != null) {
      // Goal direction as a signed weekly change: lose 0.5 => -0.5.
      final want = lose ? -rate : rate;
      final toward = perWeek! * want.sign; // positive = moving the right way
      if (toward <= 0.02) {
        pace = Pace.wrongWay;
      } else if (toward >= rate * 1.25) {
        pace = Pace.ahead;
      } else if (toward >= rate * 0.75) {
        pace = Pace.onTrack;
      } else {
        pace = Pace.behind;
      }
    }
  }

  final Map<int, double> weights;
  final bool lose;
  final double rate;
  final double? targetKg;
  final int today;

  int? firstDay, lastDay;
  double? first, latest, change7, change30;

  /// Trend in kg per week (negative = losing).
  double? perWeek;
  Pace pace = Pace.unknown;

  bool get hasData => latest != null;
  double? get total => latest == null ? null : latest! - first!;

  /// kg still to go to the target (always positive), or null.
  double? get toGo {
    if (targetKg == null || latest == null) return null;
    final d = lose ? latest! - targetKg! : targetKg! - latest!;
    return d > 0 ? d : 0;
  }

  /// Day the target is reached at the goal rate (from the latest weigh-in).
  int? get goalEta {
    final g = toGo;
    if (g == null || rate <= 0) return null;
    return lastDay! + (g / rate * 7).ceil();
  }

  /// Day the target is reached at your actual trend, or null if not heading there.
  int? get trendEta {
    final g = toGo;
    if (g == null || perWeek == null) return null;
    if (g == 0) return today;
    final toward = lose ? -perWeek! : perWeek!;
    if (toward <= 0.02) return null;
    return lastDay! + (g / toward * 7).ceil();
  }

  /// The goal line's weight on [day], starting from your weight [from] days ago.
  double? goalLine(int startDay, int day) {
    final w0 = weightOn(weights, startDay) ?? first;
    if (w0 == null) return null;
    final sign = lose ? -1 : 1;
    return w0 + sign * rate * (day - startDay) / 7;
  }

  String get paceText => switch (pace) {
        Pace.ahead => 'Ahead of plan',
        Pace.onTrack => 'On track',
        Pace.behind => 'Behind plan',
        Pace.wrongWay => lose ? 'Going the wrong way' : 'Not gaining yet',
        Pace.unknown => 'Need more weigh-ins',
      };
}

/// One Monday-to-Sunday week of body data.
class BodyWeek {
  BodyWeek(this.start);
  final int start;
  int stepDays = 0, stepSum = 0, gymDays = 0;
  double? change; // kg change over the week (end weight minus previous week's end)

  int? get avgSteps => stepDays == 0 ? null : (stepSum / stepDays).round();
}

/// The last [count] weeks (oldest first), the current one included.
List<BodyWeek> bodyWeeks({
  required Map<int, int> steps,
  required Map<int, double> weights,
  required Set<int> gymDays,
  int count = 8,
  int? today,
}) {
  final t = today ?? todayKey();
  final cur = weekStartOf(t);
  final out = <BodyWeek>[];
  for (var i = count - 1; i >= 0; i--) {
    final w = BodyWeek(cur - 7 * i);
    for (var d = w.start; d < w.start + 7 && d <= t; d++) {
      final s = steps[d];
      if (s != null && s > 0) {
        w.stepDays++;
        w.stepSum += s;
      }
      if (gymDays.contains(d)) w.gymDays++;
    }
    // Only count a change when both ends of the week have a weigh-in nearby.
    final endDay = math.min(w.start + 6, t);
    final hasIn = weights.keys.any((d) => d >= w.start && d <= endDay);
    final a = weightOn(weights, w.start - 1), b = weightOn(weights, endDay);
    if (hasIn && a != null && b != null) w.change = b - a;
    out.add(w);
  }
  return out;
}

/// Pattern lines for Insights from steps, gym and weight. Plain facts, each one
/// only when there's enough data to say it.
List<String> bodyPatterns({
  required Map<int, int> steps,
  required Map<int, double> weights,
  required Set<int> gymDays,
  required bool lose,
  required double rate,
  required int stepGoal,
  double? heightCm,
  int? today,
}) {
  final t = today ?? todayKey();
  final out = <String>[];
  final r = WeightReport(weights, lose: lose, rate: rate, today: t);
  if (r.perWeek != null) {
    final pw = r.perWeek!;
    final dir = pw < 0 ? 'losing' : 'gaining';
    out.add("You're $dir ${fmtKg(pw.abs())} kg a week against a ${lose ? 'loss' : 'gain'} goal of ${fmtKg(rate)}. ${r.paceText}.");
  }

  int? avg(int from, int to) {
    var n = 0, sum = 0;
    for (var d = from; d <= to; d++) {
      final s = steps[d];
      if (s != null && s > 0) {
        n++;
        sum += s;
      }
    }
    return n == 0 ? null : (sum / n).round();
  }

  final a7 = avg(t - 7, t - 1), p7 = avg(t - 14, t - 8);
  if (a7 != null) {
    var line = 'You averaged ${fmtSteps(a7)} steps a day over the last 7 days';
    if (p7 != null && (a7 - p7).abs() >= 500) {
      line += ', ${a7 > p7 ? 'up' : 'down'} ${fmtSteps((a7 - p7).abs())} on the week before';
    }
    out.add('$line.');
    final kg = weightOn(weights, t) ?? defaultWeightKg;
    var burn = 0;
    for (var d = t - 7; d <= t - 1; d++) {
      burn += stepKcal(steps[d] ?? 0, kg, heightCm: heightCm);
    }
    if (burn > 0) {
      out.add('Walking burned about ${fmtSteps(burn)} kcal in that week, roughly ${fmtKg(burn / kcalPerKg)} kg of fat.');
    }
  }

  final weeks = bodyWeeks(steps: steps, weights: weights, gymDays: gymDays, count: 12, today: t)
      .where((w) => w.change != null)
      .toList();
  String? split(String label, bool Function(BodyWeek) hi, String hiText, String loText) {
    final h = weeks.where(hi).toList(), l = weeks.where((w) => !hi(w)).toList();
    if (h.length < 2 || l.length < 2) return null;
    double mean(List<BodyWeek> x) => x.map((w) => w.change!).reduce((a, b) => a + b) / x.length;
    final mh = mean(h), ml = mean(l);
    if ((mh - ml).abs() < 0.1) return null;
    String say(double c) => c < 0 ? 'lost ${fmtKg(-c)} kg' : (c > 0 ? 'gained ${fmtKg(c)} kg' : 'held steady');
    return 'In $hiText you ${say(mh)} on average; in $loText you ${say(ml)}.';
  }

  final g = split('gym', (w) => w.gymDays >= 3, 'weeks with 3+ gym sessions', 'other weeks');
  if (g != null) out.add(g);
  final s = split('steps', (w) => (w.avgSteps ?? 0) >= stepGoal, 'weeks you averaged ${fmtSteps(stepGoal)}+ steps',
      'weeks below that');
  if (s != null) out.add(s);
  return out;
}
