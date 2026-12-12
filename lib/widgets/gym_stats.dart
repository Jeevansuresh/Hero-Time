import 'package:flutter/material.dart';

import '../gym.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';

enum GymRange { all, d30, d7, custom }

/// Gym sessions and muscles hit, for a date range (all sessions by default).
/// Muscles come from the tags you pick when you log the gym.
class GymStatsPanel extends StatefulWidget {
  const GymStatsPanel({super.key});

  @override
  State<GymStatsPanel> createState() => _GymStatsPanelState();
}

class _GymStatsPanelState extends State<GymStatsPanel> {
  GymRange _r = GymRange.all;
  DateTimeRange? _custom;

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _custom,
    );
    if (picked != null) {
      setState(() {
        _custom = picked;
        _r = GymRange.custom;
      });
    }
  }

  String _ago(int today, int? d) {
    if (d == null) return 'never';
    final n = today - d;
    return n == 0 ? 'today' : (n == 1 ? 'yesterday' : '$n days ago');
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final today = todayKey();
    final g = switch (_r) {
      GymRange.all => GymStats(s),
      GymRange.d30 => GymStats(s, from: today - 29),
      GymRange.d7 => GymStats(s, from: today - 6),
      GymRange.custom => GymStats(s, from: dayKey(_custom!.start), to: dayKey(_custom!.end)),
    };
    final rangeText = switch (_r) {
      GymRange.all => 'all time',
      GymRange.d30 => 'in the last 30 days',
      GymRange.d7 => 'in the last 7 days',
      GymRange.custom => '${fmtDay(g.from).split(', ').last} – ${fmtDay(g.to).split(', ').last}',
    };

    Widget pill(String label, GymRange r, {VoidCallback? onTap}) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: GestureDetector(
            onTap: onTap ?? () => setState(() => _r = r),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: _r == r ? AppColors.text : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _r == r ? AppColors.text : AppColors.line),
              ),
              child: Text(label, style: ui(12, weight: FontWeight.w600, color: _r == r ? AppColors.onAccent : AppColors.muted)),
            ),
          ),
        );

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            pill('All', GymRange.all),
            pill('30 days', GymRange.d30),
            pill('7 days', GymRange.d7),
            pill(_r == GymRange.custom ? rangeText : 'Pick dates', GymRange.custom, onTap: _pickCustom),
          ]),
        ),
        const SizedBox(height: 16),
        Text.rich(TextSpan(children: [
          TextSpan(text: '${g.sessions}', style: heading(34, weight: FontWeight.w700)),
          TextSpan(text: ' gym sessions $rangeText', style: ui(14, color: AppColors.muted)),
        ])),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Text('Muscle', style: ui(11, color: AppColors.faint))),
          SizedBox(width: 70, child: Text('Sessions', textAlign: TextAlign.right, style: ui(11, color: AppColors.faint))),
          SizedBox(width: 90, child: Text('Last trained', textAlign: TextAlign.right, style: ui(11, color: AppColors.faint))),
        ]),
        const SizedBox(height: 4),
        if (g.ranked.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Tick muscles (Chest, Back, Legs…) when you log the gym to see them here.',
                style: ui(13, color: AppColors.muted, height: 1.4)),
          )
        else
          for (final m in g.ranked)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
              child: Row(children: [
                Expanded(child: Text(m.key, style: ui(14, weight: FontWeight.w500))),
                SizedBox(
                  width: 70,
                  child: Text('${m.value}',
                      textAlign: TextAlign.right,
                      style: ui(15, weight: FontWeight.w700, color: m.value == 0 ? AppColors.clay : AppColors.text)),
                ),
                SizedBox(
                  width: 90,
                  child: Text(
                    _ago(today, g.lastHit[m.key]),
                    textAlign: TextAlign.right,
                    style: ui(12.5,
                        color: g.lastHit[m.key] == null || today - g.lastHit[m.key]! > 10 ? AppColors.clay : AppColors.muted),
                  ),
                ),
              ]),
            ),
      ]),
    );
  }
}
