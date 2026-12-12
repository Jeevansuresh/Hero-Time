import 'dart:convert';

import 'package:ember/body.dart';
import 'package:ember/coach.dart';
import 'package:ember/gym.dart';
import 'package:ember/models.dart';
import 'package:ember/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('weight trend is measured against a lose 0.5 kg/week goal', () {
    const t = 1000;
    final w = {for (var i = 0; i <= 28; i += 2) t - 28 + i: 90 - 0.5 * i / 7};
    final r = WeightReport(w, lose: true, rate: 0.5, targetKg: 85, today: t);
    expect(r.perWeek, closeTo(-0.5, 0.01));
    expect(r.pace, Pace.onTrack);
    expect(r.change7, closeTo(-0.57, 0.01)); // vs the weigh-in on or before 7 days ago
    expect(r.toGo, closeTo(3, 0.01));
    expect(r.goalEta, t + 42);

    final up = WeightReport({t - 14: 80, t: 81}, lose: true, rate: 0.5, today: t);
    expect(up.pace, Pace.wrongWay);
    final gain = WeightReport({t - 14: 80, t: 81}, lose: false, rate: 0.5, today: t);
    expect(gain.pace, Pace.onTrack);
  });

  test('step calories scale with weight and stride', () {
    expect(stepKcal(10000, 80), 360);
    expect(stepKcal(10000, 80, heightCm: 180), greaterThan(stepKcal(10000, 80, heightCm: 160)));
    expect(fmtSteps(12345), '12,345');
  });

  Future<AppStore> store({List<Map<String, Object>> entries = const [], Map<String, Object> extra = const {}}) async {
    final t = todayKey();
    final gym = Habit(
        id: 'gym',
        name: 'Gym',
        emoji: '•',
        kind: HabitKind.build,
        target: 4,
        color: 0,
        tags: ['Chest', 'Back', 'Legs'],
        createdDay: t - 60);
    SharedPreferences.setMockInitialValues({
      'flutter.habits_v1': jsonEncode([gym.toJson()]),
      'flutter.entries_v1': jsonEncode(entries),
      ...extra,
    });
    final s = AppStore();
    await s.load();
    return s;
  }

  test('gym stats count sessions and muscles over a range, all sessions by default', () async {
    final t = todayKey();
    final s = await store(entries: [
      {'h': 'gym', 'd': t - 40, 'ok': true, 't': ['Chest', 'Back']},
      {'h': 'gym', 'd': t - 3, 'ok': true, 't': ['Chest']},
      {'h': 'gym', 'd': t - 1, 'ok': false},
    ]);
    final all = GymStats(s);
    expect(all.sessions, 2);
    expect(all.muscles, {'Chest': 2, 'Back': 1, 'Legs': 0});
    expect(all.lastHit['Back'], t - 40);
    final week = GymStats(s, from: t - 6);
    expect(week.sessions, 1);
    expect(week.muscles['Back'], 0);
    expect(s.gymDays, {t - 40, t - 3});
  });

  test('weights persist, back up, and reach Claude without today\'s steps', () async {
    final t = todayKey();
    final s = await store(extra: {
      'flutter.steps_v1': jsonEncode({'${t - 1}': 8000, '$t': 3000}),
    });
    s.logWeight(t - 7, 82.34);
    s.logWeight(t, 81.8);
    expect(s.weights[t - 7], 82.3);
    expect(s.weightAt(t - 1), 82.3);
    final f = Coach.facts(s);
    expect((f['goal'] as Map)['direction'], 'lose weight');
    expect((f['goal'] as Map)['kg_per_week'], 0.5);
    expect((f['weight'] as Map)['latest_kg'], 81.8);
    final byDay = (f['steps'] as Map)['by_day'] as Map;
    expect(byDay.length, 1);
    expect((byDay.values.single as Map)['steps'], 8000);
    expect((f['gym'] as Map)['muscle_sessions_all_time'], {'Chest': 0, 'Back': 0, 'Legs': 0});

    final backup = s.exportJson();
    final s2 = await store();
    expect(s2.importJson(backup), isTrue);
    expect(s2.weights[t], 81.8);
    expect(s2.steps[t - 1], 8000);
  });
}
