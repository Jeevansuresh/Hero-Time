import 'package:flutter/material.dart';

import '../models.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/habit_card.dart';
import '../widgets/clay.dart';
import 'habit_editor_screen.dart';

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
