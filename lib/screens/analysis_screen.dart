import 'package:flutter/material.dart';

import '../coach.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/gym_stats.dart';
import 'coach_widgets.dart';

/// Analysis: for each area, Claude writes what's lacking, what's going wrong, the
/// possible side effects, how it could affect you and why not slipping today
/// matters. Below that, plain gym numbers: sessions and muscles hit.
class AnalysisScreen extends StatelessWidget {
  const AnalysisScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return CoachBuilder(builder: (context, b) {
      final items = [...?b?.analysis];
      const rank = {'bad': 0, 'watch': 1, 'good': 2};
      items.sort((x, y) => (rank[x.status] ?? 1).compareTo(rank[y.status] ?? 1));
      return AppScaffold(
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
            children: [
              Text('Analysis', style: heading(28)),
              const SizedBox(height: 3),
              Text('Written by Claude from your habits, steps, gym and weight', style: ui(12.5, color: AppColors.muted)),
              const SizedBox(height: 16),
              const CoachStatus(),
              for (final f in items) _FindingCard(f: f),
              if (s.habits.isNotEmpty) ...[
                const BarLabel('GYM STATS'),
                const GymStatsPanel(),
              ],
            ],
          ),
        ),
      );
    });
  }
}

class _FindingCard extends StatelessWidget {
  const _FindingCard({required this.f});
  final Finding f;

  @override
  Widget build(BuildContext context) {
    final (chip, color, fill) = switch (f.status) {
      'bad' => ('NEEDS FIXING', AppColors.clay, AppColors.claySoft),
      'good' => ('GOING WELL', AppColors.olive, AppColors.oliveSoft),
      _ => ('WATCH', AppColors.warn, AppColors.claySoft),
    };
    Widget part(String label, String text) => text.trim().isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: ui(12, weight: FontWeight.w700, color: AppColors.muted)),
              const SizedBox(height: 3),
              Text(text, style: ui(14, height: 1.5)),
            ]),
          );
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: AppColors.surface, boxShadow: warmShadow),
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
        Text(f.title, style: ui(17.5, weight: FontWeight.w800, height: 1.3)),
        part("What's lacking", f.lacking),
        part("What's going wrong", f.goingWrong),
        part('Possible side effects', f.sideEffects),
        part('How it could affect you', f.affectsYou),
        if (f.whyToday.trim().isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: fill.withValues(alpha: .7), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Why not slipping today matters', style: ui(12, weight: FontWeight.w700, color: color)),
              const SizedBox(height: 3),
              Text(f.whyToday, style: ui(14, height: 1.5, weight: FontWeight.w600)),
            ]),
          ),
      ]),
    );
  }
}
