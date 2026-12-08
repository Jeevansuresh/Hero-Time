// Habit score over a range, outcome analytics, and loading data saved by older versions.
import 'dart:convert';

import 'package:ember/models.dart';
import 'package:ember/outcomes.dart';
import 'package:ember/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = todayKey();

  Future<AppStore> gymStore({required int startedDaysAgo, required bool? Function(int ago) mark, Map<String, Object>? extra}) async {
    final habit = Habit(
      id: 'gym',
      name: 'Gym',
      emoji: '🏋️',
      kind: HabitKind.build,
      target: 4,
      color: 0xFFC0D72D,
      tags: [],
      createdDay: today - startedDaysAgo,
    );
    final entries = [
      for (var ago = startedDaysAgo; ago >= 1; ago--)
        if (mark(ago) != null) {'h': 'gym', 'd': today - ago, 'ok': mark(ago)}
    ];
    SharedPreferences.setMockInitialValues({
      'flutter.habits_v1': jsonEncode([habit.toJson()]),
      'flutter.entries_v1': jsonEncode(entries),
      ...?extra,
    });
    final s = AppStore();
    await s.load();
    return s;
  }

  test('range score counts followed days over total days, from the start day', () async {
    // Started 10 days ago; done on days 10..6 ago, missed 5..3, nothing logged after.
    final s = await gymStore(startedDaysAgo: 10, mark: (ago) => ago >= 6 ? true : (ago >= 3 ? false : null));
    final r = rangeStats(s, s.habits.single, today - 29, today);
    expect(r.clipped, isTrue);
    expect(r.from, today - 10);
    expect(r.total, 11);
    expect(r.followed, 5);
    expect(r.missed, 3);
    expect(r.unlogged, 3);
    expect(r.longestRun, 5);
    expect(r.currentRun, 0);
  });

  test('skipping the gym warns about losing fitness and muscle', () async {
    final s = await gymStore(startedDaysAgo: 28, mark: (ago) => ago % 7 == 0);
    final r = rangeStats(s, s.habits.single, today - 27, today);
    final o = outcomeFor(s.habits.single, r);
    expect(o.tier, Tier.slipping);
    expect(o.points.join(' '), contains('muscle'));
  });

  test('a consistent gym habit gets praise and the benefits', () async {
    final s = await gymStore(startedDaysAgo: 28, mark: (ago) => ago % 7 < 5);
    final r = rangeStats(s, s.habits.single, today - 27, today);
    final o = outcomeFor(s.habits.single, r, name: 'Jeevan');
    expect(o.tier, Tier.strong);
    expect(o.title, 'Excellent work, Jeevan.');
    expect(o.points.join(' '), contains('strength'));
  });

  test('settings from the old themed version still load; the old default name is dropped', () async {
    final s = await gymStore(startedDaysAgo: 3, mark: (_) => true, extra: {
      'flutter.settings_v1': jsonEncode({
        'petName': 'Ben',
        'alien': 'fourarms',
        'music': true,
        'musicTrack': 'builtin_classic',
        'unlockAll': true,
        'sound': false,
        'slots': [
          [true, 7, 30],
          [false, 12, 0],
          [true, 22, 15]
        ],
      }),
    });
    expect(s.settings.petName, '');
    expect(s.settings.unlockAll, isTrue);
    expect(s.settings.sound, isFalse);
    expect(s.settings.slots[0].hour, 7);
    expect(s.settings.toJson().containsKey('alien'), isFalse);
  });

  test('an old backup imports, and a custom name is kept', () async {
    final s = await gymStore(startedDaysAgo: 1, mark: (_) => null);
    final backup = jsonEncode({
      'app': 'ember',
      'v': 1,
      'habits': [s.habits.single.toJson()],
      'entries': [
        {'h': 'gym', 'd': today - 1, 'ok': true, 'n': 'Legs'}
      ],
      'settings': {'petName': 'Jeevan', 'alien': 'heatblast', 'music': false},
    });
    expect(s.importJson(backup), isTrue);
    expect(s.settings.petName, 'Jeevan');
    expect(s.entry('gym', today - 1)?.note, 'Legs');
  });
}
