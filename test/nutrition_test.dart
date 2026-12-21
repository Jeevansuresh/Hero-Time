import 'dart:math' as math;

import 'package:ember/models.dart';
import 'package:ember/nutrition.dart';
import 'package:ember/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reads a ChatGPT sync link', () {
    const link = '[Sync to Hero Time](https://jeevansuresh.github.io/Hero-Time/sync/'
        '?d=2026-12-20&m=White+rice~200+g+cooked~260~5~57~0~1~0;Chicken%20curry~250+g~390~45~8~19~2~0;Gulab+jamun~2+pieces~300~4~45~12~1~32.5)';
    final m = parseMeals(link)!;
    expect(m.day, dayKey(DateTime(2026, 12, 20)));
    expect(m.items.length, 3);
    expect(m.items[0].name, 'White rice');
    expect(m.items[0].qty, '200 g cooked');
    expect(m.items[1].name, 'Chicken curry');
    expect(m.items[1].protein, 45);
    expect(m.items[2].addedSugar, 32.5);
    expect(m.items.every((f) => f.source == 'chatgpt'), isTrue);
    // The same link again has the same fingerprint.
    expect(parseMeals(link)!.fingerprint, m.fingerprint);
    expect(parseMeals('herotime://sync?m=Egg~1~70~6~0~5~0~0')!.items.single.kcal, 70);
  });

  test('reads a copied markdown table; only added sugar counts', () {
    const reply = '''Here's what you ate:

| Food | Amount | Calories (kcal) | Protein (g) | Carbs (g) | Fat (g) | Fiber (g) | Added sugar (g) |
|---|---|---|---|---|---|---|---|
| **Rice** | 1 cup | ~205 kcal | 4.3 g | 45 | 0.4 | 0.6 | 0 |
| Chicken breast, cooked | 250 g | 1,040 | 78 | 0 | 9 | 0 | 0 |
| Masala chai | 1 cup | 90 | 3 | 12 | 3 | 0 | 8 |
| **Total** | | 1,335 | 85 | 57 | 12 | 0.6 | 8 |
''';
    final m = parseMeals(reply)!;
    expect(m.items.length, 3);
    expect(m.items[0].name, 'Rice');
    expect(m.items[0].kcal, 205);
    expect(m.items[1].kcal, 1040);
    expect(m.items[2].addedSugar, 8);
    expect(m.day, isNull);

    const natural = '''| Item | Qty | kcal | Protein | Sugar |
|---|---|---|---|---|
| Banana | 1 | 105 | 1 | 14 |''';
    final n = parseMeals(natural)!;
    expect(n.items.single.addedSugar, 0); // plain "Sugar" may be natural: not counted
    expect(parseMeals('I ate rice and chicken'), isNull);
  });

  test('calorie target follows the weight goal and never drops below resting burn', () {
    final t = NutritionTargets(kg: 80, lose: true, rate: 0.5, heightCm: 178, age: 28, male: true);
    // BMR = 800 + 1112.5 - 140 + 5 = 1777.5; x1.4 = 2488.5; minus 550 = 1938.5
    expect(t.rest, closeTo(1777.5, 0.1));
    expect(t.kcal, closeTo(1938.5, 0.1));
    expect(t.protein, 145);
    final steps = NutritionTargets(kg: 80, lose: true, rate: 0.5, heightCm: 178, age: 28, male: true, avgSteps: 10000);
    expect(steps.walking, greaterThan(300));
    final aggressive = NutritionTargets(kg: 55, lose: true, rate: 1.0, heightCm: 160, age: 40, male: false);
    expect(aggressive.kcal, math.max(aggressive.rest, 1200));
    expect(aggressive.floored, isTrue);
    expect(NutritionTargets(kg: 80, lose: true, rate: 0.5, kcalOverride: 2100).kcal, 2100);
  });

  test("today's budget makes up for earlier days this week", () {
    final mon = weekStartOf(dayKey(DateTime(2026, 12, 23))); // Mon 21 Dec
    final wed = mon + 2;
    // Monday 500 over, Tuesday not logged: 5 days left, so 100 less today.
    final b = todayBudget(target: 2000, kcalByDay: {mon: 2500}, today: wed);
    expect(b.carried, 500);
    expect(b.kcal, 1900);
    expect(todayBudget(target: 2000, kcalByDay: {mon: 9000}, today: mon + 6).kcal, 1500); // capped at -25%
    final avg = averageKcal({wed - 1: 1800, wed - 3: 2200, wed: 5000}, wed);
    expect(avg.avg, 2000);
    expect(avg.days, 2);
  });

  test('store imports meals once, keeps them in backups', () async {
    SharedPreferences.setMockInitialValues({});
    final s = AppStore();
    await s.load();
    final m = parseMeals('https://x/sync/?m=Oats~60+g~230~8~40~4~6~0;Honey~1+tbsp~64~0~17~0~0~17')!;
    expect(s.alreadyImported(m), isFalse);
    expect(s.importMeals(m), 2);
    expect(s.alreadyImported(m), isTrue);
    final t = Totals.of(s.foodOn(todayKey()));
    expect(t.kcal, 294);
    expect(t.addedSugar, 17);

    final backup = s.exportJson();
    final s2 = AppStore();
    SharedPreferences.setMockInitialValues({});
    await s2.load();
    expect(s2.importJson(backup), isTrue);
    expect(s2.food.length, 2);
    s2.deleteFood(s2.food.first.id);
    expect(s2.food.length, 1);
  });

  test('activities come through the link and a table, and raise the budget', () {
    final m = parseMeals('https://jeevansuresh.github.io/Hero-Time/sync/?d=2026-12-21&a=Badminton~60~330;Swimming~30~250')!;
    expect(m.items, isEmpty);
    expect(m.activities.length, 2);
    expect(m.activities[0].name, 'Badminton');
    expect(m.activities[0].minutes, 60);
    expect(m.activities[1].kcal, 250);

    const reply = '''| Food | Amount | Calories (kcal) | Protein (g) |
|---|---|---|---|
| Dosa | 2 | 340 | 8 |

| Activity | Duration (min) | Calories burned (kcal) |
|---|---|---|
| Football | 90 | 720 |
''';
    final t = parseMeals(reply)!;
    expect(t.items.single.name, 'Dosa');
    expect(t.activities.single.kcal, 720);
    expect(t.activities.single.minutes, 90);

    final mon = weekStartOf(dayKey(DateTime(2026, 12, 23)));
    final b = todayBudget(target: 2000, kcalByDay: {mon: 2400}, burnedByDay: {mon: 400, mon + 2: 300}, today: mon + 2);
    expect(b.carried, 0); // Monday's extra food was covered by its activity
    expect(b.kcal, 2300);
    expect(activityKcal(7, 60, 70), closeTo(420, 0.1));
  });
}
