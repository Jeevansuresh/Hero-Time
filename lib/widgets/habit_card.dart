import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../screens/habit_detail_screen.dart';
import '../screens/log_sheet.dart';
import '../stats.dart';
import '../store.dart';
import '../sfx.dart';
import '../theme.dart';
import 'clay.dart';

/// Tick (done) or cross (missed) [day] for [h], with sound, haptics and a snackbar.
/// Tapping the answer that's already set clears the day. If that day has a note or
/// tags, the log sheet opens instead so nothing is thrown away by accident.
void markDay(BuildContext context, Habit h, int day, bool done) {
  final s = StoreScope.read(context);
  final cur = s.entry(h.id, day);
  if (cur != null && cur.done == done && cur.hasDetails) {
    showLogSheet(context, h, day);
    return;
  }
  final before = statsFor(h, s.doneDays(h.id), todayKey()).weekDone;
  final after = s.mark(h, day, done);
  final sameWeek = weekStartOf(day) == weekStartOf(todayKey());
  HapticFeedback.lightImpact();
  Sfx.play(switch (after) {
    true => sameWeek && before < h.target && before + 1 >= h.target ? 'goal' : 'check',
    false => 'slip',
    null => 'undo',
  });

  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  if (after == null) return;
  final when = day == todayKey() ? '' : ' for ${fmtDay(day)}';
  m.showSnackBar(SnackBar(
    persist: false, // snackbars with an action otherwise stay until tapped
    duration: const Duration(seconds: 3),
    content: Text('${h.name}: ${after ? h.doneLabel : h.missLabel}$when'),
    action: SnackBarAction(
      label: after && h.tags.isNotEmpty ? 'Add details' : 'Add note',
      onPressed: () => showLogSheet(context, h, day),
    ),
  ));
}

/// One habit on Today: serif name, a subline with priority and streak, and the
/// check button. Tap opens the habit; long-press the check for missed or notes.
class HabitCard extends StatelessWidget {
  const HabitCard({super.key, required this.habit, required this.done});
  final Habit habit;
  final Set<int> done;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final h = habit;
    final today = todayKey();
    final st = statsFor(h, done, today);
    final state = s.entry(h.id, today)?.done; // true done, false missed, null not logged
    final start = startDayOf(h, done);
    final isDone = state == true;

    final parts = <InlineSpan>[TextSpan(text: h.isQuit ? 'Quit · ${h.priority.label}' : h.priority.label)];
    String? note;
    var warn = false;
    if (st.weekly) {
      note = '${st.weekDone}/${h.target} this week';
      if (st.streak > 0) note += ' · ${st.streak} wk streak';
    } else if (st.streak > 0) {
      note = h.isQuit ? '${st.streak} ${st.streak == 1 ? 'day' : 'days'} clean' : '${st.streak} day streak';
    } else if (today - 1 >= start && !done.contains(today - 1)) {
      note = h.isQuit ? 'Slipped yesterday' : 'Missed yesterday';
      warn = true;
    }
    if (note != null) {
      parts.add(const TextSpan(text: ' · '));
      parts.add(TextSpan(
          text: note, style: warn ? ui(12.5, weight: FontWeight.w600, color: AppColors.clay) : null));
    }

    void open() => Navigator.push(context, MaterialPageRoute(builder: (_) => HabitDetailScreen(habitId: h.id)));

    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: warmShadow),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          onLongPress: () => showLogSheet(context, h, today),
          splashColor: AppColors.clay.withValues(alpha: 0.06),
          highlightColor: AppColors.clay.withValues(alpha: 0.03),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 11, 10, 11),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        h.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: heading(18).copyWith(
                          decoration: isDone ? TextDecoration.lineThrough : null,
                          decorationColor: AppColors.text.withValues(alpha: 0.35),
                          decorationThickness: 1.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text.rich(TextSpan(children: parts), style: ui(12.5, weight: FontWeight.w400, color: AppColors.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CheckButton(
                  done: isDone,
                  missed: state == false,
                  quit: h.isQuit,
                  label: '${isDone ? h.doneLabel : 'Mark ${h.doneLabel.toLowerCase()}'}: ${h.name}',
                  onTap: () => markDay(context, h, today, true),
                  onLongPress: () => showDayPicker(context, h, today),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small sheet for one day: big ✓ / ✕, plus a link to the full log sheet.
Future<void> showDayPicker(BuildContext context, Habit h, int day) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) {
      final s = StoreScope.of(sheet);
      final state = s.entry(h.id, day)?.done;
      void pick(bool done) {
        Navigator.pop(sheet);
        markDay(context, h, day, done);
      }

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(h.name, style: heading(22)),
            const SizedBox(height: 3),
            Text('${fmtDay(day)}${day == todayKey() ? ' · Today' : ''}', style: ui(13, color: AppColors.muted)),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _BigChoice(
                    label: h.missLabel,
                    icon: Icons.close_rounded,
                    selected: state == false,
                    color: AppColors.clay,
                    onTap: () => pick(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _BigChoice(
                    label: h.doneLabel,
                    icon: h.isQuit ? Icons.shield_rounded : Icons.check_rounded,
                    selected: state == true,
                    color: AppColors.olive,
                    onTap: () => pick(true),
                  ),
                ),
              ],
            ),
            if (state != null) ...[
              const SizedBox(height: 6),
              Text('Tap the filled one again to clear this day.',
                  textAlign: TextAlign.center, style: ui(12, color: AppColors.muted)),
            ],
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                Navigator.pop(sheet);
                showLogSheet(context, h, day);
              },
              icon: const Icon(Icons.edit_note_rounded, color: AppColors.clay),
              label: Text('Notes, tags or another date', style: ui(14, weight: FontWeight.w600, color: AppColors.clay)),
            ),
          ],
        ),
      );
    },
  );
}

class _BigChoice extends StatelessWidget {
  const _BigChoice({required this.label, required this.icon, required this.selected, required this.color, required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: selected ? color : AppColors.bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? color : AppColors.line, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: selected ? AppColors.onAccent : color),
            const SizedBox(width: 8),
            Text(label, style: ui(15, weight: FontWeight.w600, color: selected ? AppColors.onAccent : AppColors.text)),
          ],
        ),
      ),
    );
  }
}
