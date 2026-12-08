import 'package:flutter/material.dart';

import '../models.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/habit_card.dart';
import '../widgets/heatmap.dart';
import 'habit_editor_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _addHabit(BuildContext context, AppStore s, Progress p) {
    final slots = habitSlots(p.level, s.settings.unlockAll);
    if (s.habits.length >= slots) {
      final next = nextSlotLevel(p.level);
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardHi,
          surfaceTintColor: Colors.transparent,
          title: Text('All $slots habit slots in use', style: heading(19)),
          content: Text(
            next == null
                ? 'You have every slot. Delete a habit to make room.'
                : 'Another slot opens at Level $next. Keep logging, or turn on "Remove level limits" in Settings.',
            style: ui(14, color: AppColors.muted, height: 1.4),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Got it', style: ui(14, weight: FontWeight.w700))),
          ],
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
    final nextSlot = s.settings.unlockAll ? null : nextSlotLevel(p.level);
    final hour = DateTime.now().hour;
    final greet = hour < 5 ? 'Good evening' : (hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening'));
    final name = s.settings.petName.trim();
    final total = s.habits.length;
    final dayFrac = total == 0 ? 0.0 : snap.doneToday / total;
    final score = snap.overallScore;
    final today = snap.today;

    // Overall consistency across every habit.
    var sum = 0.0, days = 0, perfect = 0, run = 0;
    for (var d = today - 29; d <= today; d++) {
      final v = snap.intensity(d);
      if (v < 0 || (d == today && v < 1)) continue;
      sum += v;
      days++;
    }
    for (var d = today - 364; d <= today; d++) {
      if (snap.intensity(d) >= 1) perfect++;
    }
    for (var d = snap.intensity(today) >= 1 ? today : today - 1; snap.intensity(d) >= 1; d--) {
      run++;
    }
    final pct = days == 0 ? null : (sum / days * 100).round();

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
          children: [
            // Brand bar
            Row(
              children: [
                const AppLogo(size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Hero Time', style: heading(16)),
                      const SizedBox(height: 1),
                      Text(fmtLong(today), style: ui(12, color: AppColors.muted)),
                    ],
                  ),
                ),
                _RoundIcon(
                  icon: Icons.tune_rounded,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text(name.isEmpty ? greet : '$greet,', style: ui(15, color: AppColors.muted)),
            if (name.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(name, style: heading(32)),
            ],
            const SizedBox(height: 20),

            // Today: progress ring, level and the headline numbers.
            Panel(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Ring(
                        value: dayFrac,
                        size: 84,
                        stroke: 7,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text('${snap.doneToday}/$total', style: heading(19)),
                          Text('today', style: ui(10.5, color: AppColors.faint)),
                        ]),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              total == 0
                                  ? 'Add your first habit'
                                  : snap.doneToday == total
                                      ? 'All done today'
                                      : '${total - snap.doneToday} left today',
                              style: heading(20),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              snap.doneToday == total && total > 0
                                  ? 'Every habit is logged. Well done.'
                                  : 'Tap ✓ on a habit below to log it.',
                              style: ui(12.5, color: AppColors.muted, height: 1.35),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text('Level ${p.level}', style: ui(12.5, weight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Text('${p.xp - p.floor} / ${p.next - p.floor} XP', style: ui(12, color: AppColors.faint)),
                      const Spacer(),
                      Text(nextSlot == null ? '' : 'New slot at Lv $nextSlot',
                          style: ui(11.5, color: AppColors.faint, weight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  XpBar(value: p.fraction, color: AppColors.green, height: 6),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _Kpi(label: 'Score', value: score?.toString() ?? '—'),
                      const _VDivider(),
                      _Kpi(label: 'Streak', value: '$run'),
                      const _VDivider(),
                      _Kpi(label: 'Total XP', value: '${p.xp}'),
                    ],
                  ),
                ],
              ),
            ),

            const SectionLabel('Activity', trailing: HeatLegend(color: AppColors.green)),
            Panel(
              child: Column(
                children: [
                  Heatmap(valueFor: snap.intensity, color: AppColors.green),
                  const SizedBox(height: 16),
                  const Divider(height: 1, thickness: 1, color: AppColors.border),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _Kpi(label: '30 days', value: pct == null ? '—' : '$pct%'),
                      const _VDivider(),
                      _Kpi(label: 'Perfect days', value: '$perfect'),
                      const _VDivider(),
                      _Kpi(label: 'Habits', value: '$total'),
                    ],
                  ),
                ],
              ),
            ),

            SectionLabel(
              'Habits',
              trailing: GestureDetector(
                onTap: () => _addHabit(context, s, p),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
                  decoration: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.add_rounded, size: 16, color: AppColors.ink),
                      const SizedBox(width: 3),
                      Text('New', style: ui(12.5, weight: FontWeight.w700, color: AppColors.ink)),
                    ],
                  ),
                ),
              ),
            ),
            if (s.habits.isEmpty)
              Panel(
                onTap: () => _addHabit(context, s, p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Text('No habits yet. Tap to add your first.', style: ui(14, color: AppColors.muted)),
                  ),
                ),
              ),
            for (final h in s.habits)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: HabitCard(habit: h, done: snap.done[h.id]!),
              ),
            if (s.habits.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Center(
                  child: Text('Tap ✓ to log  ·  hold for notes  ·  tap a card for your score',
                      style: ui(11, color: AppColors.faint)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Text(value, style: heading(18)),
            const SizedBox(height: 3),
            Text(label, style: ui(11, color: AppColors.faint)),
          ],
        ),
      );
}

class _VDivider extends StatelessWidget {
  const _VDivider();

  @override
  Widget build(BuildContext context) => Container(width: 1, height: 28, color: AppColors.border);
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.cardHi,
        shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(10), child: Icon(icon, size: 20, color: AppColors.text)),
        ),
      );
}
