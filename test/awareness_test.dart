// Straight-talk messages from a real log (the backup from 22 Nov, shifted so its
// last day is today).
import 'dart:convert';

import 'package:ember/awareness.dart';
import 'package:ember/models.dart';
import 'package:ember/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _last = 20779;
const _log = [
  ['sleep', 20769, 1], ['sleep', 20768, 1], ['sugar', 20768, 0], ['gym', 20768, 0], ['quit', 20768, 0], ['eat', 20768, 0],
  ['sugar', 20769, 1], ['quit', 20769, 1], ['eat', 20769, 1], ['sugar', 20770, 1], ['gym', 20769, 0], ['eat', 20770, 1],
  ['quit', 20770, 1], ['sleep', 20770, 1], ['gym', 20770, 0], ['quit', 20771, 0], ['sleep', 20771, 0], ['gym', 20771, 0],
  ['eat', 20771, 1], ['sugar', 20771, 1], ['sleep', 20772, 1], ['sugar', 20772, 0], ['gym', 20772, 0], ['quit', 20772, 1],
  ['eat', 20772, 1], ['sugar', 20773, 1], ['gym', 20773, 0], ['sleep', 20773, 1], ['quit', 20773, 0], ['eat', 20773, 1],
  ['sugar', 20774, 1], ['gym', 20774, 0], ['sleep', 20774, 0], ['quit', 20774, 1], ['eat', 20774, 1], ['sugar', 20775, 1],
  ['gym', 20775, 0], ['sleep', 20775, 1], ['quit', 20775, 1], ['eat', 20775, 1], ['sugar', 20776, 1], ['gym', 20776, 0],
  ['sleep', 20776, 0], ['eat', 20776, 1], ['sugar', 20777, 1], ['gym', 20777, 0], ['sleep', 20777, 1], ['quit', 20777, 0],
  ['quit', 20776, 1], ['eat', 20777, 1], ['eat', 20778, 1], ['quit', 20778, 0], ['sleep', 20779, 1], ['sleep', 20778, 0],
  ['gym', 20778, 0], ['sugar', 20778, 0], ['sugar', 20779, 1], ['gym', 20779, 0], ['quit', 20779, 1],
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Awareness> load() async {
    final shift = todayKey() - _last;
    Habit h(String id, String name, HabitKind kind, int target) => Habit(
        id: id, name: name, emoji: '•', kind: kind, target: target, color: 0xFFC0D72D, tags: [], createdDay: 20768 + shift);
    final habits = [
      h('sugar', 'No sugar', HabitKind.quit, 6),
      h('gym', 'Gym', HabitKind.build, 4),
      h('sleep', 'Sleep well', HabitKind.build, 7),
      h('quit', 'No doomscrolling', HabitKind.quit, 7),
      h('eat', 'Eat clean', HabitKind.build, 6),
    ];
    final entries = [
      for (final e in _log) {'h': e[0], 'd': (e[1] as int) + shift, 'ok': e[2] == 1},
      {'h': 'eat', 'd': _last + shift, 'ok': false, 'n': 'Parrota'},
    ];
    SharedPreferences.setMockInitialValues({
      'flutter.habits_v1': jsonEncode([for (final x in habits) x.toJson()]),
      'flutter.entries_v1': jsonEncode(entries),
      'flutter.settings_v1': jsonEncode({'petName': 'Jeevan'}),
    });
    final s = AppStore();
    await s.load();
    return Awareness(s);
  }

  test('default priorities: gym and doomscrolling non-negotiable, sleep lighter', () async {
    final a = await load();
    MissionPriority p(String id) => a.reads.firstWhere((r) => r.h.id == id).h.priority;
    expect(p('gym'), MissionPriority.critical);
    expect(p('quit'), MissionPriority.critical);
    expect(p('sleep'), MissionPriority.lighter);
    expect(p('sugar'), MissionPriority.important);
  });

  test('gym is the top problem, in plain words', () async {
    final a = await load();
    expect(a.fix.first.h.id, 'gym');
    expect(a.fix.first.headline, '12 days. Not one gym session, Jeevan.');
    expect(a.verdict.title, startsWith('Gym is the problem, Jeevan. Doomscrolling is next.'));
  });

  test('doomscrolling fails are called out, never allowed', () async {
    final a = await load();
    final r = a.reads.firstWhere((r) => r.h.id == 'quit');
    expect(r.headline, 'You failed doomscrolling 2 of the last 3 days, Jeevan.');
    expect(r.extra, contains('Only 4 clean days this week.'));
  });

  test("today's note is quoted back, sugar recovery is praised", () async {
    final a = await load();
    expect(a.reads.firstWhere((r) => r.h.id == 'eat').headline, contains('"Parrota"'));
    final sugar = a.reads.firstWhere((r) => r.h.id == 'sugar');
    expect(sugar.bad, isFalse);
    expect(sugar.headline, startsWith('Slipped yesterday, back on it today'));
  });

  test('three reminders: gym in the morning, a temptation at midday, log at night', () async {
    final a = await load();
    final r = a.reminders(forToday: false);
    expect(r, hasLength(3));
    expect(r[0].body, startsWith('12 days. Not one gym session, Jeevan.'));
    expect(r[1].body, contains('doomscrolling'));
    expect(r[2].title, '⌚ Log your day, Jeevan');
    expect(r[2].body, contains("that's 13 days"));
  });
}
