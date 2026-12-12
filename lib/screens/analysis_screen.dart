import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../coach.dart';
import '../gym.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'coach_widgets.dart';

/// Analysis: Claude's read on what's lacking, what's going wrong, the side effects,
/// how it hits you and why today matters. Plus gym stats and muscles hit.
class AnalysisScreen extends StatelessWidget {
  const AnalysisScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return CoachBuilder(builder: (context, b) {
      final bad = b?.analysis.where((f) => !f.good).toList() ?? const <Finding>[];
      final good = b?.analysis.where((f) => f.good).toList() ?? const <Finding>[];
      return AppScaffold(
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
            children: [
              Text('Analysis', style: heading(28)),
              const SizedBox(height: 3),
              Text("Claude's read on your habits, steps, gym and weight", style: ui(12.5, color: AppColors.muted)),
              const SizedBox(height: 16),
              const CoachStatus(),
              if (b != null) _Verdict(title: b.verdict.title, body: b.verdict.body, ok: bad.every((f) => f.status != 'bad')),
              if (bad.isNotEmpty) ...[
                BarLabel("WHAT'S GOING WRONG", trailing: '${bad.length}', color: AppColors.clay),
                for (final f in bad) _FindingCard(f: f),
              ],
              if (good.isNotEmpty) ...[
                const BarLabel('HOLDING UP'),
                for (final f in good) _FindingCard(f: f),
              ],
              const BarLabel('GYM'),
              _GymPanel(read: b?.gym),
              if (s.habits.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text('Add a habit on Today first.', style: ui(14, color: AppColors.muted)),
                ),
            ],
          ),
        ),
      );
    });
  }
}

class _Verdict extends StatelessWidget {
  const _Verdict({required this.title, required this.body, required this.ok});
  final String title, body;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final c = ok ? AppColors.olive : AppColors.clay;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: ok ? AppColors.oliveSoft : AppColors.claySoft),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text("TODAY'S VERDICT", style: eyebrow(size: 10, color: c).copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.8)),
        const SizedBox(height: 10),
        Text(title, style: heading(22)),
        const SizedBox(height: 10),
        Text(body, style: ui(14, color: AppColors.text, height: 1.5)),
      ]),
    );
  }
}

class _FindingCard extends StatefulWidget {
  const _FindingCard({required this.f});
  final Finding f;

  @override
  State<_FindingCard> createState() => _FindingCardState();
}

class _FindingCardState extends State<_FindingCard> {
  late bool _open = widget.f.bad;

  @override
  Widget build(BuildContext context) {
    final f = widget.f;
    final (chip, color) = switch (f.status) {
      'bad' => ('GOING WRONG', AppColors.clay),
      'good' => ('GOING WELL', AppColors.olive),
      _ => ('WATCH', AppColors.warn),
    };
    Widget part(String label, String text, {bool strong = false}) => text.trim().isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: eyebrow(size: 9.5, color: strong ? color : AppColors.muted).copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.4)),
              const SizedBox(height: 4),
              Text(text, style: ui(13.5, height: 1.5, weight: strong ? FontWeight.w600 : FontWeight.w400)),
            ]),
          );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: AppColors.surface, boxShadow: warmShadow),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                AreaChip(area: f.area),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: color.withValues(alpha: .3)),
                  ),
                  child: Text(chip, style: eyebrow(size: 9, color: color).copyWith(fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 12),
              Text(f.title, style: ui(f.bad ? 18 : 16, weight: FontWeight.w800, height: 1.3)),
              if (_open) ...[
                part(f.good ? "WHAT'S WORKING" : "WHAT'S LACKING", f.lacking),
                part('POSSIBLE SIDE EFFECTS', f.sideEffects),
                part('HOW IT AFFECTS YOU', f.affectsYou),
                if (f.whyToday.trim().isNotEmpty)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: (f.good ? AppColors.oliveSoft : AppColors.claySoft).withValues(alpha: .6),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f.good ? 'WHAT TODAY PROTECTS' : "WHY TODAY CAN'T SLIP",
                          style: eyebrow(size: 9.5, color: color).copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.4)),
                      const SizedBox(height: 4),
                      Text(f.whyToday, style: ui(13.5, height: 1.5, weight: FontWeight.w600)),
                    ]),
                  ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Tap for side effects and why today matters', style: ui(12, color: AppColors.faint)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

enum _GymRange { all, d30, d7, custom }

class _GymPanel extends StatefulWidget {
  const _GymPanel({this.read});
  final Note? read;

  @override
  State<_GymPanel> createState() => _GymPanelState();
}

class _GymPanelState extends State<_GymPanel> {
  _GymRange _r = _GymRange.all;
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
        _r = _GymRange.custom;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final today = todayKey();
    final g = switch (_r) {
      _GymRange.all => GymStats(s),
      _GymRange.d30 => GymStats(s, from: today - 29),
      _GymRange.d7 => GymStats(s, from: today - 6),
      _GymRange.custom => GymStats(s, from: dayKey(_custom!.start), to: dayKey(_custom!.end)),
    };
    final ranked = g.ranked;
    final top = ranked.isEmpty ? 1 : math.max(1, ranked.first.value);
    final read = widget.read;

    Widget pill(String label, _GymRange r, {VoidCallback? onTap}) => Padding(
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
            pill('All sessions', _GymRange.all),
            pill('30 days', _GymRange.d30),
            pill('7 days', _GymRange.d7),
            pill(_r == _GymRange.custom ? '${fmtDay(g.from).split(', ').last} – ${fmtDay(g.to).split(', ').last}' : 'Custom',
                _GymRange.custom,
                onTap: _pickCustom),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [
          _Num('${g.sessions}', 'sessions'),
          _Num(g.perWeek.toStringAsFixed(1), 'per week'),
          _Num(g.lastSession == null ? '–' : (today - g.lastSession! == 0 ? 'Today' : '${today - g.lastSession!}d ago'), 'last session'),
        ]),
        if (read != null && read.title.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(read.title, style: ui(15, weight: FontWeight.w800, height: 1.3)),
          const SizedBox(height: 4),
          Text(read.body, style: ui(13.5, height: 1.5)),
        ],
        const SizedBox(height: 16),
        Text('Muscles hit', style: ui(13, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(
          g.sessions == 0
              ? 'No gym sessions in this range.'
              : '${g.tagged} of ${g.sessions} sessions tagged with muscles. Tag them when you log the gym.',
          style: ui(11.5, color: AppColors.faint),
        ),
        const SizedBox(height: 10),
        if (ranked.isEmpty)
          Text('Add muscle tags (Chest, Back, Legs…) to your gym habit to see this.', style: ui(13, color: AppColors.muted))
        else
          for (final m in ranked)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(children: [
                SizedBox(width: 78, child: Text(m.key, style: ui(13, weight: FontWeight.w500))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: m.value / top,
                      minHeight: 10,
                      backgroundColor: AppColors.empty,
                      color: m.value == 0 ? AppColors.clay : AppColors.olive,
                    ),
                  ),
                ),
                SizedBox(width: 30, child: Text('${m.value}', textAlign: TextAlign.right, style: ui(13, weight: FontWeight.w700))),
                SizedBox(
                  width: 62,
                  child: Text(
                    g.lastHit[m.key] == null ? 'never' : '${today - g.lastHit[m.key]!}d ago',
                    textAlign: TextAlign.right,
                    style: ui(11.5,
                        color: g.lastHit[m.key] == null || today - g.lastHit[m.key]! > 10 ? AppColors.clay : AppColors.faint),
                  ),
                ),
              ]),
            ),
      ]),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num(this.value, this.label);
  final String value, label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: heading(22)),
          Text(label, style: ui(11.5, color: AppColors.muted)),
        ]),
      );
}
