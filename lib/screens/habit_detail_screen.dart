import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../body.dart';

import '../models.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/clay.dart';
import 'habit_editor_screen.dart';
import 'log_sheet.dart';
import '../widgets/gym_stats.dart';

class HabitDetailScreen extends StatefulWidget {
  const HabitDetailScreen({super.key, required this.habitId});
  final String habitId;

  @override
  State<HabitDetailScreen> createState() => _HabitDetailScreenState();
}

class _HabitDetailScreenState extends State<HabitDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final habitId = widget.habitId;
    final s = StoreScope.of(context);
    final h = s.habitById(habitId);
    if (h == null) return const Scaffold();

    final done = s.doneDays(h.id);
    final today = todayKey();
    final st = statsFor(h, done, today);
    final color = Color(h.color);
    final start = startDayOf(h, done);
    final entries = s.entriesFor(h.id).toList()..sort((a, b) => b.day.compareTo(a.day));

    // Tag breakdown, last 30 days (e.g. which muscles you've hit).
    final counts = <String, int>{};
    for (final e in entries) {
      if (e.day < today - 29 || !e.done) continue;
      for (final t in e.tags) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    final tagRows = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxCount = tagRows.isEmpty ? 1 : tagRows.first.value;
    final untouched = h.tags.where((t) => !counts.containsKey(t)).toList();


    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 48),
          children: [
            Row(
              children: [
                RoundButton(icon: Icons.arrow_back_rounded, label: 'Back', outlined: false, onTap: () => Navigator.maybePop(context)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: AppColors.claySoft, borderRadius: BorderRadius.circular(999)),
                  child: Text(h.priority.label, style: ui(12, weight: FontWeight.w600, color: AppColors.clayDeep)),
                ),
                RoundButton(
                  icon: Icons.tune_rounded,
                  label: 'Edit habit',
                  outlined: false,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HabitEditorScreen(habit: h))),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(h.name, style: heading(36)),
                  const SizedBox(height: 2),
                  Text('${h.isQuit ? 'Quit' : 'Build'} · ${h.goalText}',
                      style: ui(13, weight: FontWeight.w400, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Panel(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Last 5 weeks · tap a day to log it', style: ui(12.5, color: AppColors.muted)),
                const SizedBox(height: 12),
                DayCalendar(
                  from: math.max(start, weekStartOf(today - 28)),
                  to: today,
                  stateFor: (d) => s.entry(h.id, d)?.done ?? (done.contains(d) ? true : null),
                  onTap: (d) => showLogSheet(context, h, d),
                ),
                const SizedBox(height: 4),
                Row(children: [
                  _legend(AppColors.olive, h.doneLabel),
                  const SizedBox(width: 14),
                  _legend(AppColors.claySoft, h.missLabel),
                ]),
              ]),
            ),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: SectionLabel('Your numbers')),
            Row(
              children: [
                Expanded(
                    child: _StatTile(
                        label: 'This week',
                        value: '${[for (var d = weekStartOf(today); d <= today; d++) d].where(done.contains).length} / ${h.target}',
                        unit: h.isQuit ? 'clean days' : 'days',
                        fill: AppColors.oliveSoft,
                        color: AppColors.olive)),
                const SizedBox(width: 8),
                Expanded(
                    child: _StatTile(
                        label: 'Last 30 days',
                        value: '${done.where((d) => d > today - 30).length}',
                        unit: h.isQuit ? 'clean days' : 'days')),
                const SizedBox(width: 8),
                Expanded(child: _StatTile(label: 'Total', value: '${st.total}', unit: h.isQuit ? 'clean' : 'days')),
              ],
            ),
            if (isGymHabit(h)) ...[
              const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: SectionLabel('Muscles hit')),
              const GymStatsPanel(),
            ] else if (tagRows.isNotEmpty) ...[
              const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: SectionLabel('Last 30 days')),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final r in tagRows) _TagBar(label: r.key, count: r.value, max: maxCount, color: color),
                    if (untouched.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Not hit yet: ${untouched.join(', ')}', style: ui(12, color: AppColors.muted, height: 1.4)),
                    ],
                  ],
                ),
              ),
            ],
            const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: SectionLabel('Log')),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                child: Text('Nothing logged yet. Tap the check on Today, or a day in the calendar above.',
                    style: ui(13.5, color: AppColors.muted, height: 1.4)),
              ),
            for (final e in entries.take(150))
              _EntryTile(entry: e, habit: h, color: color, onTap: () => showLogSheet(context, h, e.day)),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, required this.unit, this.fill, this.color = AppColors.text});
  final String label, value, unit;
  final Color? fill;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      decoration: BoxDecoration(
        color: fill ?? AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: fill == null ? warmShadow : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: ui(11.5, weight: FontWeight.w600, color: AppColors.text)),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: heading(24, weight: FontWeight.w700, color: color))),
          Text(unit, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(11, color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _TagBar extends StatelessWidget {
  const _TagBar({required this.label, required this.count, required this.max, required this.color});
  final String label;
  final int count, max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(width: 88, child: Text(label, overflow: TextOverflow.ellipsis, style: ui(13))),
          Expanded(child: XpBar(value: count / max, color: color, height: 8)),
          SizedBox(
            width: 30,
            child: Text('$count', textAlign: TextAlign.right, style: ui(13, weight: FontWeight.w600, color: AppColors.muted)),
          ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.habit, required this.color, required this.onTap});
  final Entry entry;
  final Habit habit;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: e.done ? color : AppColors.danger),
                ),
                const SizedBox(width: 10),
                Text(fmtDay(e.day), style: ui(14, weight: FontWeight.w600)),
                const Spacer(),
                Text(e.done ? habit.doneLabel : habit.missLabel, style: ui(12, color: AppColors.muted)),
              ],
            ),
            if (e.tags.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final t in e.tags) TagPill(label: t, selected: true, color: color, small: true)],
              ),
            ],
            if (e.note.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(e.note, style: ui(13.5, color: AppColors.muted, height: 1.45)),
            ],
          ],
        ),
      ),
    );
  }
}

/// and the day calendar.


Widget _legend(Color c, String label) => Row(children: [
      Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(label, style: ui(11.5, color: AppColors.muted)),
    ]);
