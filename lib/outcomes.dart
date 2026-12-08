import 'models.dart';
import 'stats.dart';
import 'store.dart';

/// How a habit went over a chosen stretch of days.
class RangeStats {
  RangeStats({
    required this.from,
    required this.to,
    required this.followed,
    required this.missed,
    required this.total,
    required this.longestRun,
    required this.currentRun,
    required this.expected,
    required this.clipped,
  });

  /// First and last day counted (inclusive). [from] is moved up to the habit's
  /// start when the range begins before it ([clipped] is then true).
  final int from, to;
  final int followed, missed, total;
  final int longestRun, currentRun;

  /// Successful days the weekly goal asks for over [total] days.
  final double expected;
  final bool clipped;

  int get unlogged => total - followed - missed;

  /// Followed days / total days, 0..1.
  double get rate => total == 0 ? 0 : followed / total;

  /// Followed days against the weekly goal, 0..1 (a 4/7 habit done 4 days a week is 1.0).
  double get adherence => expected <= 0 ? 0 : (followed / expected).clamp(0.0, 1.0);
}

RangeStats rangeStats(AppStore s, Habit h, int from, int to) {
  final done = s.doneDays(h.id);
  final start = startDayOf(h, done);
  final today = todayKey();
  final end = to > today ? today : to;
  final begin = from < start ? start : from;
  var followed = 0, missed = 0, run = 0, longest = 0;
  for (var d = begin; d <= end; d++) {
    final e = s.entry(h.id, d);
    if (e?.done == true) {
      followed++;
      run++;
      if (run > longest) longest = run;
    } else {
      if (e?.done == false) missed++;
      // Today isn't over, so an unlogged today doesn't end the run.
      if (!(d == today && e == null)) run = 0;
    }
  }
  final total = end >= begin ? end - begin + 1 : 0;
  return RangeStats(
    from: begin,
    to: end,
    followed: followed,
    missed: missed,
    total: total,
    longestRun: longest,
    currentRun: run,
    expected: h.target * total / 7.0,
    clipped: begin > from,
  );
}

enum Tier { strong, steady, slipping }

/// What the numbers mean for you: praise and the benefits when you're consistent,
/// the likely cost when you're not. General, well-established findings only.
class Outcome {
  const Outcome(this.tier, this.title, this.summary, this.points);
  final Tier tier;
  final String title, summary;
  final List<String> points;
}

class _Science {
  const _Science(this.pattern, {required this.strong, required this.steady, required this.slipping});
  final String pattern;
  final List<String> strong, steady, slipping;
}

const _science = <String, _Science>{
  'gym': _Science(
    r'gym|workout|train|lift|run|exercise|sport|walk|yoga|cardio',
    strong: [
      'Training 3 or more times a week is enough for steady gains in strength and muscle; most people measure clear strength gains within 6 to 8 weeks.',
      'Regular resistance training improves insulin sensitivity and bone density, and lowers resting blood pressure.',
      'Consistent exercise is one of the most reliable ways to lift mood and sleep quality.',
    ],
    steady: [
      'Training about twice a week is roughly enough to keep the muscle and strength you have, but progress slows.',
      'Gaps of more than a week or two start to cost cardio fitness first.',
    ],
    slipping: [
      'Cardio fitness (VO2max) starts dropping within 2 to 4 weeks of not training.',
      'Strength holds for about 2 to 3 weeks off, then muscle size and strength begin to decline.',
      'Long gaps mean the next sessions feel harder and soreness returns, which makes skipping again more likely.',
    ],
  ),
  'sleep': _Science(
    r'sleep|bed|rest',
    strong: [
      '7 or more hours a night supports muscle recovery, focus and a steadier mood.',
      'Good sleep keeps hunger hormones in balance, which makes eating well noticeably easier.',
    ],
    steady: [
      'Irregular sleep timing alone affects energy and focus, even when total hours are fine.',
    ],
    slipping: [
      'Regularly sleeping under 7 hours is linked to more hunger and cravings the next day.',
      'Short sleep slows reaction time and focus about as much as mild alcohol intoxication.',
      'Poor sleep reduces recovery from training and weakens the immune response.',
    ],
  ),
  'sugar': _Science(
    r'sugar|sweet|dessert|soda|chocolate|candy',
    strong: [
      'Taste adapts: after a few weeks with less sugar, cravings usually fade and sweet foods taste sweeter.',
      'Fewer blood sugar spikes means steadier energy through the afternoon.',
    ],
    steady: [
      'Occasional sweets are fine; it is the daily habit that keeps cravings strong.',
    ],
    slipping: [
      'Frequent added sugar drives energy spikes and crashes, and keeps cravings coming back.',
      'Sugary drinks and snacks add calories that do not keep you full, which makes fat loss harder.',
      'Over years, high added sugar intake is linked to weight gain, type 2 diabetes and dental decay.',
    ],
  ),
  'eat': _Science(
    r'eat|food|diet|clean|junk|meal|calorie|protein|nutrition',
    strong: [
      'Body composition is mostly decided in the kitchen; consistent clean days are what move body fat.',
      'Enough protein spread through the day helps keep and build muscle.',
    ],
    steady: [
      'A few off days a week can cancel out much of the calorie deficit built on the good ones.',
    ],
    slipping: [
      'Fat loss depends far more on diet than on exercise; frequent off days usually stall it.',
      'Ultra-processed food tends to make people eat more calories without feeling fuller.',
    ],
  ),
  'scroll': _Science(
    r'scroll|phone|instagram|social|reels|screen|youtube|tiktok',
    strong: [
      'In controlled studies, cutting social media to about 30 minutes a day reduced loneliness and low mood within 3 weeks.',
      'Less passive scrolling means longer stretches of focus and more time for the things you said matter.',
    ],
    steady: [
      'Even a few heavy scrolling days a week keep attention fragmented and make deep work harder.',
    ],
    slipping: [
      'Heavy passive scrolling is linked to lower mood, more anxiety and comparison.',
      'Screens late at night delay sleep and reduce sleep quality.',
      'Frequent switching to your phone fragments attention; it takes minutes to refocus each time.',
    ],
  ),
};

const _habitScience = (
  strong: 'Research on habit formation suggests about 66 days of repetition, on average, for a behaviour to become automatic. You are building exactly that.',
  steady: 'A single missed day does not hurt habit formation, but repeated misses slow it down.',
  slipping: 'Habits become automatic through repetition; frequent misses keep this one feeling like hard work.',
);

String? _kindOf(Habit h) {
  for (final e in _science.entries) {
    if (RegExp(e.value.pattern, caseSensitive: false).hasMatch(h.name)) return e.key;
  }
  return null;
}

/// Strong at 85%+ of the weekly goal, steady at 60%+, otherwise slipping.
Outcome outcomeFor(Habit h, RangeStats r, {String name = ''}) {
  final pct = (r.adherence * 100).round();
  final tier = r.adherence >= 0.85 ? Tier.strong : (r.adherence >= 0.6 ? Tier.steady : Tier.slipping);
  final sci = _science[_kindOf(h)];
  final you = name.isEmpty ? '' : ', $name';
  final what = h.isQuit ? 'clean days' : 'days';
  final goal = h.target == 7 ? 'every day' : '${h.target} days a week';

  final points = <String>[
    ...switch (tier) {
      Tier.strong => sci?.strong ?? const [],
      Tier.steady => [...?sci?.steady, ...?sci?.slipping.take(1)],
      Tier.slipping => sci?.slipping ?? const [],
    },
    switch (tier) {
      Tier.strong => _habitScience.strong,
      Tier.steady => _habitScience.steady,
      Tier.slipping => _habitScience.slipping,
    },
  ];

  return switch (tier) {
    Tier.strong => Outcome(
        tier,
        'Excellent work$you.',
        '${r.followed} of ${r.total} $what, $pct% of your goal of $goal. This is what real consistency looks like. Here is what it is building:',
        points,
      ),
    Tier.steady => Outcome(
        tier,
        'Good, with room to grow.',
        '${r.followed} of ${r.total} $what, $pct% of your goal of $goal. You are holding on, but the gaps cost something:',
        points,
      ),
    Tier.slipping => Outcome(
        tier,
        'This one is slipping$you.',
        '${r.followed} of ${r.total} $what, only $pct% of your goal of $goal. If this keeps up, here is what science says happens:',
        points,
      ),
  };
}
