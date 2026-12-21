import 'package:flutter/material.dart';

import '../coach.dart';
import '../store.dart';
import '../theme.dart';
import 'root_shell.dart';

/// Name and emoji for an analysis/action area: a habit id, or weight / steps / gym.
(String, String) areaLabel(AppStore s, String area) {
  final h = s.habitById(area);
  if (h != null) return (h.emoji, h.name);
  return switch (area.toLowerCase()) {
    'weight' => ('⚖️', 'Weight'),
    'steps' => ('👟', 'Steps'),
    'gym' => ('🏋️', 'Gym'),
    'food' => ('🍽️', 'Food'),
    'sleep' => ('🌙', 'Sleep'),
    _ => ('•', area.isEmpty ? 'General' : '${area[0].toUpperCase()}${area.substring(1)}'),
  };
}

class AreaChip extends StatelessWidget {
  const AreaChip({super.key, required this.area});
  final String area;

  @override
  Widget build(BuildContext context) {
    final (e, n) = areaLabel(StoreScope.of(context), area);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(999), border: Border.all(color: AppColors.line)),
      child: Text('$e  $n', style: ui(11.5, weight: FontWeight.w600, color: AppColors.muted)),
    );
  }
}

/// Section label with a short coloured bar.
class BarLabel extends StatelessWidget {
  const BarLabel(this.text, {super.key, this.trailing, this.color = AppColors.olive});
  final String text;
  final String? trailing;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 26, 0, 12),
        child: Row(children: [
          Container(width: 16, height: 3, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Text(text, style: eyebrow(size: 11).copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.8)),
          const Spacer(),
          if (trailing != null) Text(trailing!, style: ui(11.5, color: AppColors.faint)),
        ]),
      );
}

/// Shows whether Claude is writing, failed, or needs a key.
class CoachStatus extends StatelessWidget {
  const CoachStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final brief = Coach.brief.value;
    return FutureBuilder<String?>(
      future: Coach.apiKey(),
      builder: (context, snap) {
        String? text;
        var retry = false;
        if (snap.connectionState == ConnectionState.done && snap.data == null) {
          text = 'Add your Claude API key in Settings and Claude will write your analysis, actions and reminders.';
        } else if (Coach.busy.value) {
          text = brief == null ? 'Claude is reading your log…' : 'Claude is updating this from your latest log…';
        } else if (Coach.error.value != null) {
          text = Coach.error.value;
          retry = true;
        } else if (brief != null && !brief.isToday) {
          text = 'This is from an earlier day. Claude will rewrite it shortly.';
          retry = true;
        } else if (brief == null && snap.connectionState == ConnectionState.done) {
          text = 'Claude has not written this yet.';
          retry = true;
        }
        if (text == null) return const SizedBox.shrink();
        return GestureDetector(
          onTap: retry ? () => Coach.refresh(s, force: true) : () => RootShell.goTo(context, 3),
          child: Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(children: [
              if (Coach.busy.value) ...[
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.olive)),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(text, style: ui(13, color: AppColors.muted, height: 1.4))),
              if (retry) Text('Retry', style: ui(13, weight: FontWeight.w700, color: AppColors.olive)),
            ]),
          ),
        );
      },
    );
  }
}

/// Rebuilds when Claude's brief, busy flag or error changes.
class CoachBuilder extends StatelessWidget {
  const CoachBuilder({super.key, required this.builder});
  final Widget Function(BuildContext, Brief?) builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Coach.brief, Coach.busy, Coach.error]),
        builder: (context, _) => builder(context, Coach.brief.value),
      );
}
