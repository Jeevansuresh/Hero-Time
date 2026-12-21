import 'package:flutter/material.dart';

import '../body.dart';
import '../models.dart';
import '../nutrition.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/habit_card.dart';
import '../widgets/clay.dart';
import 'food_screen.dart';
import 'habit_editor_screen.dart';
import 'steps_screen.dart';
import 'weight_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _addHabit(BuildContext context, AppStore s, Progress p) {
    final slots = habitSlots(p.level, s.settings.unlockAll);
    if (s.habits.length >= slots) {
      final next = nextSlotLevel(p.level);
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('All $slots habit slots in use', style: heading(22)),
              const SizedBox(height: 8),
              Text(
                next == null
                    ? 'You have every slot. Delete a habit to make room.'
                    : 'Another slot opens at Level $next. Keep logging, or turn on "Remove level limits" in Settings.',
                style: ui(14, weight: FontWeight.w400, color: AppColors.muted, height: 1.5),
              ),
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.text,
                  foregroundColor: AppColors.onAccent,
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: Text('Got it', style: ui(14, weight: FontWeight.w600, color: AppColors.onAccent)),
              ),
            ],
          ),
        ),
      );
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => const HabitEditorScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final snap = Snapshot(s);
    final p = progressOf(s);
    final hour = DateTime.now().hour;
    final greet = hour < 5 ? 'Good evening' : (hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening'));
    final name = s.settings.petName.trim();
    final total = s.habits.length;
    final left = total - snap.doneToday;
    final score = snap.overallScore;
    var best = 0;
    for (final h in s.habits) {
      final st = statsFor(h, snap.done[h.id]!, snap.today);
      if (!st.weekly && st.streak > best) best = st.streak;
    }
    const words = ['No', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten'];
    String w(int n) => n < words.length ? words[n] : '$n';
    final line = total == 0
        ? 'Fresh start today.'
        : left == 0
            ? 'All done. Rest easy.'
            : snap.doneToday == 0
                ? '${w(total)} to go today.'
                : '${w(snap.doneToday)} down, ${w(left).toLowerCase()} to go.';

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
          children: [
            // Brand bar
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Row(
                children: [
                  const AppLogo(size: 30),
                  const SizedBox(width: 10),
                  Text('Hero Time', style: heading(17, weight: FontWeight.w700)),
                  const Spacer(),
                  RoundButton(icon: Icons.add_rounded, label: 'New habit', onTap: () => _addHabit(context, s, p)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 4, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(fmtLong(snap.today).replaceAll(' · ', ', '), style: ui(13, weight: FontWeight.w400, color: AppColors.muted)),
                  const SizedBox(height: 4),
                  Text(name.isEmpty ? '$greet.' : '$greet, $name.', style: heading(30)),
                  Text(line, style: heading(30, color: AppColors.clay, style: FontStyle.italic)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 10,
                    child: StatChip(
                        value: score?.toString() ?? '-', label: 'Hero score', fill: AppColors.claySoft, color: AppColors.clay),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 10,
                    child: StatChip(value: '$best', label: 'Best streak', fill: AppColors.oliveSoft, color: AppColors.olive),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 13,
                    child: LevelChip(
                      level: p.level,
                      fraction: p.fraction,
                      caption: '${p.xp - p.floor} / ${p.next - p.floor} XP',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const _BodyRow(),
            const SizedBox(height: 10),
            const _FoodCard(),
            const SizedBox(height: 16),
            if (s.habits.isEmpty)
              Panel(
                onTap: () => _addHabit(context, s, p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text('No habits yet. Tap + to add your first.', style: ui(14, color: AppColors.muted)),
                  ),
                ),
              ),
            for (final h in s.habits)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: HabitCard(habit: h, done: snap.done[h.id]!),
              ),
            if (s.habits.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Center(
                  child: Text('Tap a habit for its score. Hold the check to mark a miss.',
                      textAlign: TextAlign.center, style: ui(12, weight: FontWeight.w400, color: AppColors.muted)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Steps and weight side by side; each opens its own screen.
class _BodyRow extends StatelessWidget {
  const _BodyRow();

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final st = s.settings;
    final today = todayKey();
    final steps = s.steps[today];
    final kg = s.weightAt();
    final r = WeightReport(s.weights, lose: st.goalLose, rate: st.goalRate, targetKg: st.goalTargetKg, today: today);
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Panel(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            onTap: () => open(const StepsScreen()),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('Steps', style: ui(12.5, weight: FontWeight.w600)),
                const Spacer(),
                const Icon(Icons.directions_walk_rounded, size: 18, color: AppColors.clay),
              ]),
              const SizedBox(height: 6),
              Text(!st.stepsLinked ? 'Connect' : fmtSteps(steps ?? 0), style: heading(22, weight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                !st.stepsLinked
                    ? 'Sync from your phone'
                    : '≈ ${fmtSteps(stepKcal(steps ?? 0, kg ?? defaultWeightKg, heightCm: st.heightCm))} kcal · ${((steps ?? 0) / st.stepGoal * 100).round()}%',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ui(11.5, color: AppColors.muted),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Panel(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            onTap: () => open(const WeightScreen()),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('Weight', style: ui(12.5, weight: FontWeight.w600)),
                const Spacer(),
                GestureDetector(
                  onTap: () => showWeightSheet(context),
                  child: const Icon(Icons.add_circle_outline_rounded, size: 19, color: AppColors.clay, semanticLabel: 'Log weight'),
                ),
              ]),
              const SizedBox(height: 6),
              Text(kg == null ? 'Log it' : '${fmtKg(kg)} kg', style: heading(22, weight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                r.perWeek == null
                    ? '${st.goalLose ? 'Lose' : 'Gain'} ${fmtKg(st.goalRate)} kg/wk goal'
                    : '${fmtKg(r.perWeek!, sign: true)} kg/wk · ${r.paceText.toLowerCase()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ui(11.5, color: AppColors.muted),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Today's calories against the budget, protein and added sugar; opens Food.
class _FoodCard extends StatelessWidget {
  const _FoodCard();

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final today = todayKey();
    final t = s.nutritionTargets;
    final tot = Totals.of(s.foodOn(today));
    final goal = s.budgetFor(today).kcal;
    final left = goal - tot.kcal;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FoodScreen())),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Food', style: ui(12.5, weight: FontWeight.w600)),
          const Spacer(),
          GestureDetector(
            onTap: () => pasteFromChatGpt(context, day: today),
            child: Row(children: [
              Text('Paste from ChatGPT', style: ui(12, weight: FontWeight.w600, color: AppColors.clay)),
              const SizedBox(width: 4),
              const Icon(Icons.content_paste_rounded, size: 16, color: AppColors.clay),
            ]),
          ),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(fmtKcal(tot.kcal), style: heading(22, weight: FontWeight.w700)),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 3),
            child: Text('/ ${fmtKcal(goal)} kcal', style: ui(12.5, color: AppColors.muted)),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(left >= 0 ? '${fmtKcal(left)} left' : '${fmtKcal(-left)} over',
                style: ui(12.5, weight: FontWeight.w600, color: left < 0 ? AppColors.clay : AppColors.olive)),
          ),
        ]),
        const SizedBox(height: 8),
        XpBar(value: goal <= 0 ? 0 : tot.kcal / goal, color: left < 0 ? AppColors.clay : AppColors.olive, height: 6),
        const SizedBox(height: 8),
        Text(
          'Protein ${fmtG(tot.protein)}/${fmtG(t.protein)} g · Added sugar ${fmtG(tot.addedSugar)}/${fmtG(t.addedSugarLimit)} g',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ui(11.5, color: tot.addedSugar > t.addedSugarLimit ? AppColors.clay : AppColors.muted),
        ),
      ]),
    );
  }
}
