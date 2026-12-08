import 'models.dart';
import 'store.dart';

/// Straight talk from the log. Reads each habit's recent ✓ / ✕ days and turns them
/// into plain sentences: what's happening, what it costs you, and what to do today.
/// Everything runs on the phone; no AI, no internet.

class _Kind {
  const _Kind(this.pattern, this.cost, this.gain, this.act, {this.night});
  final String pattern;
  final List<String> cost, gain, act;
  final String? night;
}

const _kinds = <String, _Kind>{
  'gym': _Kind(
    r'gym|workout|train|lift|run|exercise|sport|walk',
    [
      'Muscle you built over months goes in weeks. Strength is the first thing to slip.',
      "Skip long enough and you're not maintaining anymore. You're starting over.",
      'Every week off, you get weaker and softer. The mirror notices before you do.',
    ],
    ["That's how muscle actually gets built.", "Strength is stacking. Don't hand it back."],
    ['Today, even 30 minutes. Pack the bag now.', 'Go before the day gets loud. Excuses get stronger after 6 pm.'],
  ),
  'eat': _Kind(
    r'eat|food|diet|clean|junk|meal|calorie',
    [
      "Body fat doesn't move on junk food. You can't out-train a bad plate.",
      'Every junk meal pushes your fat-loss goal another day away.',
    ],
    ['This is the work that actually moves body fat.', 'Clean plates, quiet wins. Keep stacking them.'],
    ['Decide lunch now, before hunger decides for you.', 'Eat at home today. No outside food.'],
  ),
  'sugar': _Kind(
    r'sugar|sweet|dessert|soda|chocolate',
    [
      'Sugar crashes wreck your energy and your mood, and the cravings come back stronger.',
      "That sugar is why you feel flat, and why the fat isn't moving.",
    ],
    ['Cravings get weaker with every clean day.', 'Your energy is steadier for it. Keep it clean.'],
    ['No "just one". Not today.', 'When the craving hits, drink water and wait ten minutes.'],
  ),
  'sleep': _Kind(
    r'sleep|bed|rest',
    ["Bad sleep makes tomorrow's gym harder and tomorrow's cravings stronger.", 'Short nights make every other habit harder.'],
    ['Good sleep is quietly carrying everything else.'],
    ['Phone down by 11:30 tonight.'],
    night: 'Phone down by 11:30. Sleep is what makes tomorrow work.',
  ),
  'scroll': _Kind(
    r'scroll|phone|instagram|social|reels|screen|youtube',
    [
      'Every hour on it is an hour stolen from your goals, and you come out of it less happy, not more.',
      "Scrolling feels like a break. It isn't. It drains your mood, your focus and the time you said you'd spend on your goals.",
      "That scrolling isn't rest. It's the thing making your days feel worse and keeping your goals out of reach.",
    ],
    ['Your focus is coming back, and so is your time. Protect it.', 'Clean days are the days you actually move toward your goals. Keep stacking them.'],
    ['Phone in another room for the first and last hour of today.', 'Delete the app for today if you have to.'],
    night: 'Phone out of the bedroom tonight. No scrolling in bed.',
  ),
};

String _pick(List<String> l, int salt) => l[salt.abs() % l.length];

/// The read on one habit.
class Read {
  Read({
    required this.h,
    required this.severity,
    required this.headline,
    required this.cost,
    required this.gain,
    required this.act,
    required this.extra,
    required this.week,
    required this.missRun,
    required this.okRun,
    required this.label,
    required this.kind,
    this.night,
  });

  final Habit h;

  /// 3 = critical, 2 = slipping, 1 = recovering, 0 = going well.
  final int severity;
  final String headline, cost, gain, act, extra, label;
  final String? kind, night;

  /// Last 7 days, oldest → today: true ✓, false ✕, null not logged.
  final List<bool?> week;
  final int missRun, okRun;

  bool get bad => severity >= 2;
  int get score => severity * h.priority.weight;
}

class Awareness {
  Awareness(this.store, {int? salt})
      : today = todayKey(),
        name = store.settings.petName.trim() {
    final s = salt ?? today;
    for (var i = 0; i < store.habits.length; i++) {
      reads.add(_read(store.habits[i], s + i));
    }
    fix = reads.where((r) => r.bad).toList()..sort((a, b) => b.score.compareTo(a.score));
    keep = reads.where((r) => !r.bad).toList()..sort((a, b) => b.okRun.compareTo(a.okRun));
  }

  final AppStore store;
  final int today;
  final String name;

  /// ", Jeevan" when a name is set, otherwise nothing.
  String get _n => name.isEmpty ? '' : ', $name';
  final List<Read> reads = [];
  late final List<Read> fix, keep;

  Read _read(Habit h, int salt) {
    Entry? at(int d) => store.entry(h.id, d);
    final lower = h.name.toLowerCase();
    final thing = h.isQuit ? lower.replaceFirst(RegExp(r'^no\s+'), '') : lower;
    final label = h.isQuit ? '${thing[0].toUpperCase()}${thing.substring(1)}' : h.name;
    final kindId = _kinds.entries.where((e) => RegExp(e.value.pattern, caseSensitive: false).hasMatch(h.name)).firstOrNull?.key;
    final k = _kinds[kindId] ??
        _Kind('', [h.why.trim().isNotEmpty ? h.why.trim() : 'Every slip makes the next one easier.'], ['Keep it going.'],
            ['Get it done today.']);

    // Runs counted back from the most recent logged day.
    var last = today;
    while (last > today - 30 && at(last) == null) {
      last--;
    }
    var okRun = 0, missRun = 0;
    for (var d = last; at(d)?.done == true; d--) {
      okRun++;
    }
    for (var d = last; at(d)?.done == false; d--) {
      missRun++;
    }
    final week = [for (var i = 6; i >= 0; i--) at(today - i)?.done];
    final okWeek = week.where((v) => v == true).length;
    final fails3 = [0, 1, 2].where((i) => at(today - i)?.done == false).length;
    final everOk = store.entriesFor(h.id).any((e) => e.done);
    final zero = h.isQuit && h.target == 7; // "never allowed"
    final todayE = at(today), yest = at(today - 1);
    final verbOk = h.isQuit
        ? 'stayed clean on $thing'
        : switch (kindId) { 'gym' => 'hit the gym', 'sleep' => 'slept well', 'eat' => 'eaten clean', _ => 'done $lower' };

    int sev;
    String head;
    if (missRun >= 3 && !everOk) {
      sev = 3;
      head = kindId == 'gym' ? '$missRun days. Not one gym session$_n.' : '$missRun days and not one clean day on $thing$_n.';
    } else if (missRun >= 3) {
      sev = 3;
      head = h.isQuit ? "$missRun days in a row you've given in to $thing$_n." : '$missRun days in a row without $thing$_n.';
    } else if (zero && fails3 >= 2) {
      sev = 3;
      head = 'You failed $thing $fails3 of the last 3 days$_n.';
    } else if (todayE != null && !todayE.done) {
      sev = 2;
      head = todayE.note.trim().isNotEmpty
          ? 'Today\'s note says "${todayE.note.trim()}". One slip is a mistake. Two is a habit.'
          : 'You slipped on $thing today. One slip is a mistake. Two is a habit.';
    } else if (okWeek < (h.target * 0.7).ceil()) {
      sev = 2;
      head = kindId == 'sleep'
          ? "Only $okWeek good nights out of the last 7$_n. Every other night isn't a habit."
          : "Only $okWeek of the last 7 days on $thing. That's a coin flip, not a habit.";
    } else if (yest != null && !yest.done && todayE?.done == true) {
      sev = 1;
      head = "Slipped yesterday, back on it today. That's the right reflex.";
    } else if (okRun >= 3) {
      sev = 0;
      head = "$okRun days straight you've $verbOk. That's how it's done.";
    } else {
      sev = 0;
      head = '$okWeek of the last 7 days on $thing. Solid.';
    }

    final cost = _pick(k.cost, salt);
    var extra = '';
    if (zero && sev >= 2) {
      extra = ' Only $okWeek clean days this week.${cost.contains('never allowed') ? '' : ' $label is never allowed.'}';
    }
    return Read(
      h: h,
      severity: sev,
      headline: head,
      cost: cost,
      gain: _pick(k.gain, salt),
      act: _pick(k.act, salt),
      extra: extra,
      week: week,
      missRun: missRun,
      okRun: okRun,
      label: label,
      kind: kindId,
      night: k.night,
    );
  }

  /// One line for the top of Insights.
  ({String title, String body, bool ok}) get verdict {
    if (fix.isEmpty) {
      return (title: "Everything is on track$_n. Don't get comfortable.", body: 'Stack another day. Then another.', ok: true);
    }
    final next = fix.length > 1 ? '${fix[1].label} is next.' : 'Everything else is holding.';
    final body = keep.isEmpty
        ? 'Nothing is going well right now. Pick one thing and win it today.'
        : "${keep.map((r) => r.label).join(' and ')} ${keep.length > 1 ? 'are' : 'is'} going well. Don't let the slips drag ${keep.length > 1 ? 'them' : 'it'} down.";
    return (title: '${fix.first.label} is the problem$_n. $next', body: body, ok: false);
  }

  static const _tempting = {'sugar', 'eat', 'scroll'};

  /// Every habit's mark for [day] in one line, e.g. "Gym ✕ · Sleep well ✓ · Eat clean –".
  String rollCall(int day) => [
        for (final h in store.habits)
          '${h.name} ${switch (store.entry(h.id, day)?.done) { true => '✓', false => '✕', null => '–' }}'
      ].join(' · ');

  /// Habits going well, by name, for a line of praise. Null when nothing is.
  String? get praise {
    final good = keep.where((r) => r.okRun >= 3 || r.week.where((v) => v == true).length >= (r.h.target * 0.85).ceil()).toList();
    if (good.isEmpty) return null;
    final names = good.map((r) => r.h.name).toList();
    final list = names.length == 1 ? names.first : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
    final verb = names.length == 1 ? 'is' : 'are';
    return fix.isEmpty ? 'Every habit is on track, well done. $list $verb going strong.' : 'Credit where due: $list $verb going strong.';
  }

  /// The three daily reminders. [forToday] adds what's still open today to the night one.
  List<({String title, String body})> reminders({required bool forToday}) {
    final morning = fix.where((r) => !r.h.isQuit).firstOrNull ?? fix.firstOrNull;
    final midday = fix.where((r) => _tempting.contains(r.kind) && r != morning).firstOrNull ??
        fix.where((r) => r != morning).firstOrNull;
    final best = keep.firstOrNull;
    final nightLine = fix.where((r) => r.night != null).firstOrNull?.night ?? 'Phone down by 11:30.';

    String morningBody;
    if (morning != null) {
      morningBody = '${morning.headline} ${morning.cost.split('. ').first.replaceAll(RegExp(r'\.$'), '')}. ${morning.act}';
    } else if (best != null) {
      morningBody = "${best.headline} Don't break it today.";
      if (praise != null) morningBody += ' ${praise!}';
    } else {
      morningBody = 'New day. Every habit starts at zero. Win the first one early.';
    }

    String middayBody;
    if (midday != null) {
      middayBody = '${midday.headline}${midday.extra} ${midday.act}';
    } else if (best != null) {
      middayBody = "Halfway through the day. ${best.label} is on a roll. Don't let lunch or your phone undo it.";
    } else {
      middayBody = 'Halfway through the day. Stay sharp this afternoon.';
    }

    var night = 'Log every habit, honestly: ✓ or ✕.';
    if (forToday) {
      final open = store.pendingToday.map((h) => h.name).toList();
      night = open.isEmpty ? 'Everything is logged. Good.' : 'Still open: ${open.join(', ')}. Be honest: ✓ or ✕.';
    }
    final gym = fix.where((r) => r.kind == 'gym' && r.missRun > 0).firstOrNull;
    if (gym != null) night += " If the gym is ✕ again, that's ${gym.missRun + 1} days.";
    night += ' $nightLine';

    // The morning one always covers every habit: yesterday's marks, in one line.
    if (store.habits.length > 1) morningBody += ' Yesterday: ${rollCall(today - 1)}.';
    if (fix.isNotEmpty && praise != null && morning != null) middayBody += ' ${praise!}';

    return [
      (title: 'Morning brief$_n', body: morningBody),
      (title: 'Midday check', body: middayBody),
      (title: 'Log your day$_n', body: night),
    ];
  }
}
