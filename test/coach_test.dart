import 'dart:convert';

import 'package:ember/coach.dart';
import 'package:ember/models.dart';
import 'package:ember/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> reply() => {
        'verdict': {'title': 'Gym is the problem.', 'body': 'Sugar is holding.'},
        'analysis': [
          {
            'area': 'gym',
            'status': 'bad',
            'title': '5 days, no gym.',
            'lacking': 'Sessions.',
            'side_effects': 'Strength fades.',
            'affects_you': 'Fat loss slows.',
            'why_today': 'Day 6 is a habit.'
          }
        ],
        'gym': {'headline': 'Legs ignored.', 'body': 'No legs in 3 weeks.'},
        'actions': [
          {'when': 'Today', 'area': 'gym', 'title': 'Go at 7.', 'detail': 'Legs.'}
        ],
        'days': [
          for (var i = 0; i < 7; i++)
            {
              'morning': {'title': 'M$i', 'body': 'm$i'},
              'midday': {'title': 'D$i', 'body': 'd$i'},
              'night': {'title': 'N$i', 'body': 'n$i'},
            }
        ],
      };

  test('brief maps each day to its three reminders and survives the cache', () {
    final b = Brief.fromJson(reply(), day: 100, sig: 'x');
    expect(b.remindersFor(100)!.map((n) => n.title), ['M0', 'D0', 'N0']);
    expect(b.remindersFor(106)![2].body, 'n6');
    expect(b.remindersFor(107), isNull);
    expect(b.remindersFor(99), isNull);
    final back = Brief.fromJson(jsonDecode(jsonEncode(b.toJson())) as Map<String, dynamic>);
    expect(back.day, 100);
    expect(back.analysis.single.sideEffects, 'Strength fades.');
    expect(back.actions.single.title, 'Go at 7.');
    expect(back.gym.title, 'Legs ignored.');
    expect(back.remindersFor(103)![1].title, 'D3');
  });

  test('facts sent to Claude carry the log, priority, why and notes', () async {
    final today = todayKey();
    final gym = Habit(
        id: 'gym',
        name: 'Gym',
        emoji: '•',
        kind: HabitKind.build,
        target: 4,
        color: 0xFFC0D72D,
        tags: [],
        createdDay: today - 20,
        why: 'Get strong');
    SharedPreferences.setMockInitialValues({
      'flutter.habits_v1': jsonEncode([gym.toJson()]),
      'flutter.entries_v1': jsonEncode([
        {'h': 'gym', 'd': today - 1, 'ok': false, 'n': 'Too tired'},
        {'h': 'gym', 'd': today, 'ok': false},
      ]),
      'flutter.settings_v1': jsonEncode({'petName': 'Jeevan'}),
    });
    final s = AppStore();
    await s.load();
    final f = Coach.facts(s);
    final m = (f['habits'] as List).single as Map;
    expect(f['name'], 'Jeevan');
    expect(m['priority'], 'Non-negotiable');
    expect(m['why'], 'Get strong');
    expect(m['current_missed_streak'], 2);
    final days = (m['last_14_days'] as Map).values.toList();
    expect(days.length, 14);
    expect((days[12] as Map)['note'], 'Too tired');
    expect((days.last as Map)['done'], false);
  });
}
