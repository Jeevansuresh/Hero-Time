import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';

/// Shared building blocks of the Clay design: check button, stat chips, range
/// pills, the day calendar and insight cards. They read only from [AppColors].

bool _reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// 44 px round check. Outline when not done, olive fill when done.
class CheckButton extends StatelessWidget {
  const CheckButton({
    super.key,
    required this.done,
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.missed = false,
    this.quit = false,
  });
  final bool done, missed, quit;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final dur = _reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 200);
    final fill = done ? AppColors.olive : (missed ? AppColors.claySoft : AppColors.surface);
    final edge = done ? AppColors.olive : (missed ? AppColors.claySoft : AppColors.line);
    final iconColor = done ? AppColors.onAccent : (missed ? AppColors.clayDeep : AppColors.muted);
    final icon = missed && !done ? Icons.close_rounded : (quit ? Icons.shield_outlined : Icons.check_rounded);
    return Semantics(
      button: true,
      checked: done,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        onLongPress: onLongPress,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: dur,
              curve: Curves.easeOut,
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                border: Border.all(color: edge, width: 1.5),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft tinted chip with a big serif number over a caption.
class StatChip extends StatelessWidget {
  const StatChip({super.key, required this.value, required this.label, required this.fill, required this.color});
  final String value, label;
  final Color fill, color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(18)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: heading(26, weight: FontWeight.w700, color: color))),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(12, color: AppColors.text)),
          ],
        ),
      );
}

/// Level chip: surface, "Level N", clay XP bar and the XP left.
class LevelChip extends StatelessWidget {
  const LevelChip({super.key, required this.level, required this.fraction, required this.caption});
  final int level;
  final double fraction;
  final String caption;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18), boxShadow: warmShadow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Level $level', style: ui(12.5, weight: FontWeight.w600)),
            const SizedBox(height: 8),
            XpBar(value: fraction, color: AppColors.clay, height: 6),
            const SizedBox(height: 6),
            Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(11, color: AppColors.muted)),
          ],
        ),
      );
}

/// Separate pill buttons; the selected one is filled with ink.
class SegmentedPills<T> extends StatelessWidget {
  const SegmentedPills({super.key, required this.items, required this.value, required this.onChanged});
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final dur = _reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 200);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (v, label) in items)
          Semantics(
            button: true,
            selected: v == value,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(v);
              },
              child: AnimatedContainer(
                duration: dur,
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: v == value ? AppColors.text : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: v == value ? AppColors.text : AppColors.line, width: 1.5),
                ),
                child: Align(
                  widthFactor: 1,
                  child: Text(label,
                      style: ui(13, weight: FontWeight.w600, color: v == value ? AppColors.onAccent : AppColors.muted)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Monday-first calendar of [from]..[to]. Followed days are olive, missed days
/// claySoft, days outside the habit or in the future are blank, today is ringed.
class DayCalendar extends StatelessWidget {
  const DayCalendar({
    super.key,
    required this.from,
    required this.to,
    required this.stateFor,
    this.onTap,
    this.cell = 32,
  });
  final int from, to;

  /// true followed, false missed, null nothing logged (or outside the habit).
  final bool? Function(int day) stateFor;
  final ValueChanged<int>? onTap;
  final double cell;

  @override
  Widget build(BuildContext context) {
    final today = todayKey();
    final first = weekStartOf(from);
    final last = weekStartOf(to) + 6;
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final rows = <Widget>[
      Row(children: [
        for (final l in letters)
          Expanded(child: Center(child: Text(l, style: ui(11, weight: FontWeight.w500, color: AppColors.muted)))),
      ]),
      const SizedBox(height: 8),
    ];
    for (var w = first; w <= last; w += 7) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          for (var d = w; d < w + 7; d++) Expanded(child: Center(child: _cell(d, today))),
        ]),
      ));
    }
    return Semantics(container: true, child: Column(children: rows));
  }

  Widget _cell(int d, int today) {
    final inRange = d >= from && d <= to;
    final future = d > today;
    final st = inRange && !future ? stateFor(d) : null;
    final fill = st == true ? AppColors.olive : (st == false ? AppColors.claySoft : Colors.transparent);
    final fg = st == true
        ? AppColors.onAccent
        : st == false
            ? AppColors.clayDeep
            : AppColors.muted.withValues(alpha: inRange && !future ? 0.9 : 0.4);
    final label = '${fmtDay(d)}: ${st == true ? 'followed' : st == false ? 'missed' : 'not logged'}';
    final box = Container(
      width: cell,
      height: cell,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: d == today ? Border.all(color: AppColors.text, width: 2) : null,
      ),
      child: Text('${dayDate(d).day}', style: ui(11.5, weight: FontWeight.w600, color: fg)),
    );
    if (!inRange || future || onTap == null) return ExcludeSemantics(excluding: !inRange, child: box);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onTap!(d), child: box),
    );
  }
}

enum InsightKind { win, watch }

/// Soft card with an icon on the left. The icon and its label carry the meaning,
/// so wins and warnings never rely on colour alone.
class InsightCard extends StatelessWidget {
  const InsightCard({super.key, required this.kind, required this.title, required this.body, this.icon, this.points = const []});
  final InsightKind kind;
  final String title, body;
  final IconData? icon;
  final List<String> points;

  @override
  Widget build(BuildContext context) {
    final win = kind == InsightKind.win;
    final c = win ? AppColors.olive : AppColors.clay;
    final fill = win ? AppColors.oliveSoft : AppColors.claySoft;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(18)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon ?? (win ? Icons.emoji_events_outlined : Icons.warning_amber_rounded),
                size: 20, color: c, semanticLabel: win ? 'Going well' : 'Watch out'),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: heading(16)),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(body, style: ui(13, weight: FontWeight.w400, color: AppColors.text, height: 1.45)),
                ],
                for (final p in points)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 7, right: 9),
                        child: Container(width: 4, height: 4, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                      ),
                      Expanded(child: Text(p, style: ui(13, weight: FontWeight.w400, height: 1.45))),
                    ]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 44 px round icon button: outlined on the paper, or plain.
class RoundButton extends StatelessWidget {
  const RoundButton({super.key, required this.icon, required this.label, required this.onTap, this.outlined = true});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          shape: CircleBorder(side: outlined ? const BorderSide(color: AppColors.line, width: 1.5) : BorderSide.none),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 21, color: AppColors.text, semanticLabel: label)),
          ),
        ),
      );
}
