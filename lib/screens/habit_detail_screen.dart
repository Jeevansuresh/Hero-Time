import 'package:flutter/material.dart';

import '../models.dart';
import '../outcomes.dart';
import '../stats.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/heatmap.dart';
import 'habit_editor_screen.dart';
import 'log_sheet.dart';

enum _Span { week, month, custom }

class HabitDetailScreen extends StatefulWidget {
  const HabitDetailScreen({super.key, required this.habitId});
  final String habitId;

  @override
  State<HabitDetailScreen> createState() => _HabitDetailScreenState();
}

class _HabitDetailScreenState extends State<HabitDetailScreen> {
  _Span _span = _Span.month;
  DateTimeRange? _custom;

  /// The days the score covers: this month by default, the last 7 days, or a custom range.
  (int, int) _range(int today) {
    switch (_span) {
      case _Span.week:
        return (today - 6, today);
      case _Span.month:
        final t = dayDate(today);
        return (dayKey(DateTime(t.year, t.month, 1)), today);
      case _Span.custom:
        final c = _custom!;
        return (dayKey(c.start), dayKey(c.end));
    }
  }

  String _rangeLabel(int from, int to) => switch (_span) {
        _Span.week => 'Last 7 days',
        _Span.month => monthLong[dayDate(to).month - 1],
        _Span.custom => '${fmtDay(from)} – ${fmtDay(to)}',
      };

  Future<void> _pickCustom(int start) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final f = dayDate(start);
    var first = DateTime(f.year, f.month, f.day);
    if (first.isAfter(today)) first = today;
    final twoWeeks = today.subtract(const Duration(days: 13));
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: today,
      initialDateRange: _custom ?? DateTimeRange(start: twoWeeks.isBefore(first) ? first : twoWeeks, end: today),
      helpText: 'Choose days to score',
    );
    if (picked != null) {
      setState(() {
        _custom = picked;
        _span = _Span.custom;
      });
    }
  }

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
      appBar: flatAppBar(
        h.name,
        titleWidget: Row(
          children: [
            Text(h.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Flexible(child: Text(h.name, overflow: TextOverflow.ellipsis, style: heading(20))),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => HabitEditorScreen(habit: h)),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
        children: [
          Text('${h.isQuit ? 'Quit' : 'Build'} · ${h.goalText}', style: ui(13.5, color: AppColors.muted)),
          const SizedBox(height: 16),
          _SpanPicker(
            value: _span,
            onChanged: (v) => v == _Span.custom ? _pickCustom(start) : setState(() => _span = v),
          ),
          const SizedBox(height: 12),
          Builder(builder: (context) {
            final (from, to) = _range(today);
            final r = rangeStats(s, h, from, to);
            return Column(children: [
              _ScoreCard(h: h, r: r, label: _rangeLabel(from, to), color: color),
              if (r.total >= 3 && r.followed + r.missed > 0) ...[
                const SizedBox(height: 12),
                _OutcomeCard(o: outcomeFor(h, r, name: s.settings.petName.trim())),
              ],
            ]);
          }),
          const SectionLabel('All time'),
          Row(
            children: [
              Expanded(child: _StatTile(label: 'Streak', value: '${st.streak}', unit: st.unitLong, color: color, hot: true)),
              const SizedBox(width: 10),
              Expanded(child: _StatTile(label: 'Best', value: '${st.best}', unit: st.weekly ? 'weeks' : 'days', color: color)),
              const SizedBox(width: 10),
              Expanded(child: _StatTile(label: 'Score', value: st.score?.toString() ?? '—', unit: '/ 100', color: color)),
              const SizedBox(width: 10),
              Expanded(child: _StatTile(label: 'Total', value: '${st.total}', unit: h.isQuit ? 'clean' : 'days', color: color)),
            ],
          ),
          SectionLabel('Contributions', trailing: Text('Tap a day to log', style: ui(11, color: AppColors.faint))),
          Panel(
            child: Heatmap(
              weeks: 30,
              color: color,
              valueFor: (d) => d < start ? -1 : (done.contains(d) ? 1 : 0),
              missedFor: (d) => s.entry(h.id, d)?.done == false,
              onTap: (d) => showLogSheet(context, h, d),
            ),
          ),
          if (tagRows.isNotEmpty) ...[
            const SectionLabel('Last 30 days'),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final r in tagRows) _TagBar(label: r.key, count: r.value, max: maxCount, color: color),
                  if (untouched.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('Not hit yet: ${untouched.join(', ')}', style: ui(12, color: AppColors.faint, height: 1.4)),
                  ],
                ],
              ),
            ),
          ],
          const SectionLabel('Log'),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Nothing logged yet. Tap the check on the home screen, or any square above.',
                  style: ui(13.5, color: AppColors.muted, height: 1.4)),
            ),
          for (final e in entries.take(150))
            _EntryTile(entry: e, habit: h, color: color, onTap: () => showLogSheet(context, h, e.day)),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, required this.unit, required this.color, this.hot = false});
  final String label, value, unit;
  final Color color;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      decoration: BoxDecoration(
        color: hot ? color.withValues(alpha: 0.10) : AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: hot ? color.withValues(alpha: 0.35) : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: ui(9.5, weight: FontWeight.w700, color: AppColors.muted, spacing: 1.1)),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: heading(24))),
          Text(unit, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(10.5, color: AppColors.faint)),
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

class _SpanPicker extends StatelessWidget {
  const _SpanPicker({required this.value, required this.onChanged});
  final _Span value;
  final ValueChanged<_Span> onChanged;

  @override
  Widget build(BuildContext context) {
    const items = [(_Span.week, 'Last week'), (_Span.month, 'This month'), (_Span.custom, 'Custom')];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        for (final (v, label) in items)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(v),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: v == value ? AppColors.cardHi : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: v == value ? AppColors.border : Colors.transparent),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (v == _Span.custom) ...[
                    Icon(Icons.date_range_rounded, size: 14, color: v == value ? AppColors.text : AppColors.muted),
                    const SizedBox(width: 5),
                  ],
                  Text(label,
                      style: ui(13, weight: FontWeight.w600, color: v == value ? AppColors.text : AppColors.muted)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Followed days over total days for the chosen range, with the streaks inside it.
class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.h, required this.r, required this.label, required this.color});
  final Habit h;
  final RangeStats r;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final unit = h.isQuit ? 'clean days' : 'days followed';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(label, style: ui(13, weight: FontWeight.w600, color: AppColors.muted)),
          const Spacer(),
          if (r.clipped) Text('since you started', style: ui(11.5, color: AppColors.faint)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Ring(
            value: r.rate,
            size: 92,
            stroke: 8,
            color: color,
            child: Text('${(r.rate * 100).round()}%', style: heading(20)),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '${r.followed}', style: heading(40)),
                TextSpan(text: ' / ${r.total}', style: heading(22, color: AppColors.muted)),
              ])),
              const SizedBox(height: 2),
              Text(unit, style: ui(13, color: AppColors.muted)),
              const SizedBox(height: 8),
              Text(
                'Goal: ${r.expected.round()} of ${r.total} · ${(r.adherence * 100).round()}% of goal',
                style: ui(12, weight: FontWeight.w600, color: r.adherence >= 0.85 ? color : AppColors.muted),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 14),
        Row(children: [
          _Mini(label: 'Current streak', value: '${r.currentRun}d'),
          _Mini(label: 'Longest', value: '${r.longestRun}d'),
          _Mini(label: h.isQuit ? 'Slips' : 'Missed', value: '${r.missed}'),
          _Mini(label: 'Not logged', value: '${r.unlogged}'),
        ]),
      ]),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: heading(17)),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(10.5, color: AppColors.faint)),
        ]),
      );
}

/// Praise and benefits when it's going well; the likely cost when it isn't.
class _OutcomeCard extends StatelessWidget {
  const _OutcomeCard({required this.o});
  final Outcome o;

  @override
  Widget build(BuildContext context) {
    final c = switch (o.tier) { Tier.strong => AppColors.green, Tier.steady => AppColors.warn, Tier.slipping => AppColors.danger };
    final icon = switch (o.tier) {
      Tier.strong => Icons.emoji_events_rounded,
      Tier.steady => Icons.trending_flat_rounded,
      Tier.slipping => Icons.trending_down_rounded,
    };
    return Panel(
      glow: c,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: c),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(o.title, style: heading(18))),
        ]),
        const SizedBox(height: 12),
        Text(o.summary, style: ui(13.5, color: AppColors.muted, height: 1.5)),
        const SizedBox(height: 12),
        for (final p in o.points)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 7, right: 10),
                child: Container(width: 5, height: 5, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
              ),
              Expanded(child: Text(p, style: ui(13.5, height: 1.5))),
            ]),
          ),
        const SizedBox(height: 2),
        Text('General findings from exercise, sleep and behaviour research. Not medical advice.',
            style: ui(11, color: AppColors.faint, height: 1.4)),
      ]),
    );
  }
}
