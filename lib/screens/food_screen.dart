import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../body.dart';
import '../models.dart';
import '../nutrition.dart';
import '../store.dart';
import '../theme.dart';

/// Food: today's calories against your budget, protein, added sugar, what you ate,
/// the week's average, and syncing meals from your ChatGPT project.
class FoodScreen extends StatefulWidget {
  const FoodScreen({super.key});

  @override
  State<FoodScreen> createState() => _FoodScreenState();
}

class _FoodScreenState extends State<FoodScreen> {
  int _day = todayKey();

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final today = todayKey();
    final t = s.nutritionTargets;
    final byDay = s.kcalByDay;
    final items = s.foodOn(_day);
    final tot = Totals.of(items);
    final isToday = _day == today;
    final burnedByDay = s.burnedByDay;
    final burned = burnedByDay[_day] ?? 0;
    final acts = s.activitiesOn(_day);
    final budget = isToday ? s.budgetFor(today) : null;
    final goal = budget?.kcal ?? t.kcal + burned;
    final carry = budget == null ? 0.0 : budget.kcal - t.kcal - burned;
    final left = goal - tot.kcal;

    return AppScaffold(
      appBar: flatAppBar('Food', actions: [
        IconButton(
          tooltip: 'Set up ChatGPT',
          icon: const Icon(Icons.auto_awesome_outlined, color: AppColors.text),
          onPressed: () => showChatGptSetup(context),
        ),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
        children: [
          // Day switcher
          Row(children: [
            IconButton(
              tooltip: 'Previous day',
              onPressed: () => setState(() => _day--),
              icon: const Icon(Icons.chevron_left_rounded, color: AppColors.muted),
            ),
            Expanded(
              child: Text(isToday ? 'Today · ${fmtDay(_day)}' : fmtDay(_day),
                  textAlign: TextAlign.center, style: ui(14, weight: FontWeight.w600)),
            ),
            IconButton(
              tooltip: 'Next day',
              onPressed: isToday ? null : () => setState(() => _day++),
              icon: Icon(Icons.chevron_right_rounded, color: isToday ? AppColors.line : AppColors.muted),
            ),
          ]),
          const SizedBox(height: 4),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: goal <= 0 ? 0 : math.min(1, tot.kcal / goal),
                        strokeWidth: 9,
                        strokeCap: StrokeCap.round,
                        backgroundColor: AppColors.empty,
                        color: left < 0 ? AppColors.clay : AppColors.olive,
                      ),
                    ),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(fmtKcal(tot.kcal), style: heading(19, weight: FontWeight.w700)),
                      Text('eaten', style: ui(11, color: AppColors.muted)),
                    ]),
                  ]),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(left >= 0 ? '${fmtKcal(left)} kcal left' : '${fmtKcal(-left)} kcal over',
                        style: heading(22, weight: FontWeight.w700, color: left < 0 ? AppColors.clay : AppColors.text)),
                    const SizedBox(height: 4),
                    Text(
                      'Eaten ${fmtKcal(tot.kcal)} of ${fmtKcal(goal)} kcal${isToday ? ' today' : ''}',
                      style: ui(13, color: AppColors.muted),
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              // Goal + activity ± week balance = today's number, with the goal one tap away.
              Material(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => showCalorieGoalDialog(context),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.custom ? 'Your calorie goal' : 'Calorie goal (auto)', style: ui(11.5, color: AppColors.muted)),
                          const SizedBox(height: 2),
                          Text('${fmtKcal(t.kcal)} kcal a day', style: ui(15, weight: FontWeight.w700)),
                          if (burned > 0 || carry.abs() >= 1)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                [
                                  'Goal ${fmtKcal(t.kcal)}',
                                  if (burned > 0) '+ ${fmtKcal(burned)} activity',
                                  if (carry >= 1) '+ ${fmtKcal(carry)} under earlier this week',
                                  if (carry <= -1) '− ${fmtKcal(-carry)} over earlier this week',
                                  '= ${fmtKcal(goal)}',
                                ].join(' '),
                                style: ui(11.5, color: AppColors.muted, height: 1.35),
                              ),
                            ),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(color: AppColors.claySoft, borderRadius: BorderRadius.circular(999)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.edit_outlined, size: 15, color: AppColors.clay),
                          const SizedBox(width: 4),
                          Text('Set goal', style: ui(12.5, weight: FontWeight.w600, color: AppColors.clay)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const SizedBox(height: 14),
              _Bar('Protein', tot.protein, t.protein, 'g', goodWhenHigh: true),
              _Bar('Added sugar', tot.addedSugar, t.addedSugarLimit, 'g', limit: true),
              _Bar('Fiber', tot.fiber, t.fiber, 'g', goodWhenHigh: true),
              const SizedBox(height: 4),
              Row(children: [
                _Mini('Carbs', '${fmtG(tot.carbs)} g'),
                _Mini('Fat', '${fmtG(tot.fat)} g'),
                _Mini('Items', '${tot.count}'),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.clay,
                  foregroundColor: AppColors.onAccent,
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => pasteFromChatGpt(context, day: _day),
                icon: const Icon(Icons.content_paste_rounded, size: 18),
                label: Text('From ChatGPT', style: ui(13.5, weight: FontWeight.w600, color: AppColors.onAccent)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.text,
                  minimumSize: const Size.fromHeight(48),
                  side: const BorderSide(color: AppColors.line),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => showFoodSheet(context, day: _day),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text('Add manually', style: ui(13.5, weight: FontWeight.w600)),
              ),
            ),
          ]),
          SectionLabel(isToday ? 'Eaten today' : 'Eaten',
              trailing: Text('${fmtKcal(tot.kcal)} kcal', style: ui(11.5, color: AppColors.faint))),
          if (items.isEmpty)
            Panel(
              onTap: () => showChatGptSetup(context),
              child: Text(
                s.food.isEmpty
                    ? 'Nothing logged yet. Tell your ChatGPT nutrition project what you ate, then tap its "Sync to Hero Time" link. Tap here to set that up.'
                    : 'Nothing logged for this day.',
                style: ui(13.5, color: AppColors.muted, height: 1.45),
              ),
            )
          else
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(children: [
                for (final f in items)
                  _Swipe(
                    id: f.id,
                    onDelete: () {
                      s.deleteFood(f.id);
                      _undo(context, '${f.name} deleted', () => s.upsertFood(f));
                    },
                    child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    title: Text(f.name, style: ui(14.5, weight: FontWeight.w600)),
                    subtitle: Text(
                      [
                        if (f.qty.isNotEmpty) f.qty,
                        'P ${fmtG(f.protein)} · C ${fmtG(f.carbs)} · F ${fmtG(f.fat)}',
                        if (f.addedSugar > 0) 'sugar ${fmtG(f.addedSugar)} g',
                      ].join(' · '),
                      style: ui(12, color: AppColors.muted),
                    ),
                    trailing: _Trailing('${fmtKcal(f.kcal)} kcal'),
                    onTap: () => showFoodSheet(context, day: _day, item: f),
                  )),
              ]),
            ),
          if (items.isNotEmpty || acts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Text('Tap an entry to edit it. Swipe left to delete.', style: ui(11.5, color: AppColors.faint)),
            ),
          SectionLabel('Activity',
              trailing: GestureDetector(
                onTap: () => showActivitySheet(context, day: _day),
                child: Text('+ Add', style: ui(13, weight: FontWeight.w600, color: AppColors.clay)),
              )),
          if (acts.isEmpty)
            Panel(
              onTap: () => showActivitySheet(context, day: _day),
              child: Text('Swim, play badminton or football? Tell ChatGPT, or tap to add it here. Burned calories go on top of the day\'s budget.',
                  style: ui(13.5, color: AppColors.muted, height: 1.45)),
            )
          else
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(children: [
                for (final a in acts)
                  _Swipe(
                    id: a.id,
                    onDelete: () {
                      s.deleteActivity(a.id);
                      _undo(context, '${a.name} deleted', () => s.upsertActivity(a));
                    },
                    child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    leading: const Icon(Icons.local_fire_department_outlined, color: AppColors.olive),
                    title: Text(a.name, style: ui(14.5, weight: FontWeight.w600)),
                    subtitle: a.minutes > 0 ? Text('${a.minutes} min', style: ui(12, color: AppColors.muted)) : null,
                    trailing: _Trailing('−${fmtKcal(a.kcal)} kcal', color: AppColors.olive),
                    onTap: () => showActivitySheet(context, day: _day, item: a),
                  )),
              ]),
            ),
          const SectionLabel('This week'),
          _WeekPanel(byDay: byDay, target: t.kcal, burned: burnedByDay, today: today),
          SectionLabel('Your targets',
              trailing: GestureDetector(
                onTap: () => showTargetsSheet(context),
                child: Text('Edit', style: ui(13, weight: FontWeight.w600, color: AppColors.clay)),
              )),
          _TargetsPanel(t: t),
        ],
      ),
    );
  }
}

/// Swipe left to delete.
class _Swipe extends StatelessWidget {
  const _Swipe({required this.id, required this.onDelete, required this.child});
  final String id;
  final VoidCallback onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) => Dismissible(
        key: ValueKey('swipe-$id'),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => onDelete(),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 18),
          decoration: BoxDecoration(color: AppColors.claySoft, borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.delete_outline_rounded, color: AppColors.clay),
        ),
        child: child,
      );
}

/// kcal plus a small edit hint, so rows read as tappable.
class _Trailing extends StatelessWidget {
  const _Trailing(this.text, {this.color = AppColors.text});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(text, style: ui(13.5, weight: FontWeight.w600, color: color)),
        const SizedBox(width: 8),
        const Icon(Icons.edit_outlined, size: 16, color: AppColors.faint),
      ]);
}

void _undo(BuildContext context, String msg, VoidCallback undo) => ScaffoldMessenger.maybeOf(context)
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(msg), action: SnackBarAction(label: 'Undo', onPressed: undo)));

class _Bar extends StatelessWidget {
  const _Bar(this.label, this.value, this.target, this.unit, {this.goodWhenHigh = false, this.limit = false});
  final String label;
  final double value, target;
  final String unit;
  final bool goodWhenHigh, limit;

  @override
  Widget build(BuildContext context) {
    final over = limit && value > target;
    final hit = goodWhenHigh && value >= target;
    final color = over ? AppColors.clay : (hit ? AppColors.olive : (limit ? AppColors.warn : AppColors.olive.withValues(alpha: .7)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(label, style: ui(12.5, weight: FontWeight.w600)),
          const Spacer(),
          Text('${fmtG(value)} / ${fmtG(target)} $unit${limit ? ' max' : ''}',
              style: ui(12, color: over ? AppColors.clay : AppColors.muted, weight: over ? FontWeight.w600 : FontWeight.w500)),
        ]),
        const SizedBox(height: 5),
        XpBar(value: target <= 0 ? 0 : value / target, color: color, height: 7),
      ]),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: ui(15, weight: FontWeight.w700)),
          Text(label, style: ui(11.5, color: AppColors.muted)),
        ]),
      );
}

class _WeekPanel extends StatelessWidget {
  const _WeekPanel({required this.byDay, required this.target, required this.burned, required this.today});
  final Map<int, double> byDay, burned;
  final double target;
  final int today;

  @override
  Widget build(BuildContext context) {
    final days = [for (var d = today - 6; d <= today; d++) d];
    final maxV = math.max(target * 1.3, days.map((d) => byDay[d] ?? 0).fold<double>(0, math.max));
    final avg = averageKcal(byDay, today);
    final avgThisWeek = () {
      final xs = [for (var d = weekStartOf(today); d < today; d++) if ((byDay[d] ?? 0) > 0) byDay[d]!];
      return xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;
    }();
    const h = 110.0;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(avg.avg == null ? '–' : fmtKcal(avg.avg!), style: heading(24, weight: FontWeight.w700)),
              Text(avg.avg == null ? 'Avg per day, last 7 days' : 'Avg per day, last 7 days (${avg.days} logged)',
                  style: ui(11.5, color: AppColors.muted)),
              if (avg.avg != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    (avg.avg! - target).abs() < 25
                        ? 'Right on your goal'
                        : avg.avg! > target
                            ? '${fmtKcal(avg.avg! - target)} over goal'
                            : '${fmtKcal(target - avg.avg!)} under goal',
                    style: ui(12, weight: FontWeight.w600, color: avg.avg! > target + 25 ? AppColors.clay : AppColors.olive),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(avgThisWeek == null ? '–' : fmtKcal(avgThisWeek), style: heading(24, weight: FontWeight.w700)),
              Text('Avg this week, before today', style: ui(11.5, color: AppColors.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        SizedBox(
          height: h + 20,
          child: Stack(children: [
            Positioned(
              left: 0,
              right: 0,
              top: h - h * target / maxV,
              child: Container(height: 1.2, color: AppColors.clay.withValues(alpha: .45)),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final d in days)
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Container(
                      height: math.max(2, h * (byDay[d] ?? 0) / maxV),
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: (byDay[d] ?? 0) == 0
                            ? AppColors.empty
                            : ((byDay[d]! > (target + (burned[d] ?? 0)) * 1.05) ? AppColors.clay : AppColors.olive),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(weekdayShort[dayDate(d).weekday - 1].substring(0, 1),
                        style: ui(11, color: d == today ? AppColors.text : AppColors.muted, weight: FontWeight.w600)),
                  ]),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: 6),
        Text('Line = your goal of ${fmtKcal(target)} kcal. Bars turn clay when a day went over goal plus activity.',
            style: ui(11.5, color: AppColors.muted, height: 1.4)),
      ]),
    );
  }
}

class _TargetsPanel extends StatelessWidget {
  const _TargetsPanel({required this.t});
  final NutritionTargets t;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final st = s.settings;
    Widget row(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(a, style: ui(13.5, color: AppColors.muted))),
            Text(b, style: ui(13.5, weight: FontWeight.w600)),
          ]),
        );
    final missing = [
      if (s.weightAt() == null) 'weight',
      if (st.heightCm == null) 'height',
      if (st.age == null) 'age',
      if (st.male == null) 'sex',
    ];
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        row('You burn about', '${fmtKcal(t.maintenance)} kcal/day'),
        row(
          t.custom
              ? 'Your calorie goal'
              : (st.goalLose ? 'To lose ${fmtKg(st.goalRate)} kg a week' : 'To gain ${fmtKg(st.goalRate)} kg a week'),
          t.custom ? '${fmtKcal(t.kcal)} kcal (set by you)' : '${fmtKcal(t.kcal)} kcal/day',
        ),
        row('Protein', '${fmtG(t.protein)} g/day'),
        row('Added sugar', 'under ${fmtG(t.addedSugarLimit)} g/day'),
        const SizedBox(height: 6),
        Text(
          [
            t.walking == null
                ? 'Burn assumes a lightly active day. Connect steps to use your real walking.'
                : 'Burn includes about ${fmtKcal(t.walking!)} kcal of walking from your 7-day step average.',
            if (t.floored) 'Plan is held at your resting burn so it never goes too low.',
            if (missing.isNotEmpty) 'Add your ${missing.join(', ')} for a closer estimate.',
          ].join(' '),
          style: ui(11.5, color: AppColors.muted, height: 1.4),
        ),
      ]),
    );
  }
}

// ---------------- sheets ----------------

void _toast(BuildContext context, String m) => ScaffoldMessenger.maybeOf(context)
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(m)));

ButtonStyle _primary() => FilledButton.styleFrom(
      backgroundColor: AppColors.text,
      foregroundColor: AppColors.onAccent,
      minimumSize: const Size.fromHeight(50),
      shape: const StadiumBorder(),
    );

/// Reads the clipboard for a ChatGPT reply or sync link and offers to add it.
Future<void> pasteFromChatGpt(BuildContext context, {int? day}) async {
  final clip = await Clipboard.getData(Clipboard.kTextPlain);
  if (!context.mounted) return;
  var m = clip?.text == null ? null : parseMeals(clip!.text!);
  if (m == null) {
    final raw = await promptText(context,
        title: 'Paste ChatGPT reply', hint: 'Copy the reply (or its link) in ChatGPT, then paste here', maxLines: 6, action: 'Read');
    if (raw == null || !context.mounted) return;
    m = parseMeals(raw);
    if (m == null) {
      _toast(context, "Couldn't find a food table or sync link in that.");
      return;
    }
  }
  await showImportSheet(context, m, day: m.day == null ? day : null);
}

/// Shows what ChatGPT sent and adds it on "Add to Hero Time".
Future<void> showImportSheet(BuildContext context, MealImport m, {int? day}) {
  final s = StoreScope.read(context);
  var d = day ?? m.day ?? todayKey();
  final tot = Totals.of(m.items);
  final dup = s.alreadyImported(m);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.bg,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Sync from ChatGPT', style: heading(22)),
          const SizedBox(height: 4),
          Text(
              [
                if (m.items.isNotEmpty)
                  '${m.items.length} food${m.items.length == 1 ? '' : 's'} · ${fmtKcal(tot.kcal)} kcal · ${fmtG(tot.protein)} g protein',
                if (m.activities.isNotEmpty)
                  '${m.activities.length} activit${m.activities.length == 1 ? 'y' : 'ies'} · ${fmtKcal(m.activities.fold<double>(0, (a, b) => a + b.kcal))} kcal burned',
              ].join('\n'),
              style: ui(13, color: AppColors.muted, height: 1.4)),
          if (dup)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.claySoft, borderRadius: BorderRadius.circular(14)),
              child: Text('You already synced this exact meal. Adding it again will count it twice.',
                  style: ui(12.5, color: AppColors.clayDeep, height: 1.4)),
            ),
          const SizedBox(height: 12),
          Flexible(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 4), children: [
                for (final f in m.items)
                  ListTile(
                    dense: true,
                    title: Text(f.name, style: ui(14, weight: FontWeight.w600)),
                    subtitle: Text(
                      [
                        if (f.qty.isNotEmpty) f.qty,
                        'P ${fmtG(f.protein)} · C ${fmtG(f.carbs)} · F ${fmtG(f.fat)} · fiber ${fmtG(f.fiber)}',
                        'added sugar ${fmtG(f.addedSugar)} g',
                      ].join(' · '),
                      style: ui(11.5, color: AppColors.muted),
                    ),
                    trailing: Text(fmtKcal(f.kcal), style: ui(14, weight: FontWeight.w700)),
                  ),
                for (final a in m.activities)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.local_fire_department_outlined, color: AppColors.olive),
                    title: Text(a.name, style: ui(14, weight: FontWeight.w600)),
                    subtitle: a.minutes > 0 ? Text('${a.minutes} min', style: ui(11.5, color: AppColors.muted)) : null,
                    trailing: Text('−${fmtKcal(a.kcal)}', style: ui(14, weight: FontWeight.w700, color: AppColors.olive)),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final picked = await _pickDay(ctx, d);
              if (picked != null) set(() => d = picked);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(children: [
                const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.muted),
                const SizedBox(width: 10),
                Expanded(child: Text(d == todayKey() ? 'Today · ${fmtDay(d)}' : fmtDay(d), style: ui(14.5))),
                Text('Change', style: ui(13, weight: FontWeight.w600, color: AppColors.clay)),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: _primary(),
            onPressed: () {
              final n = s.importMeals(m, day: d);
              HapticFeedback.lightImpact();
              Navigator.pop(ctx);
              _toast(context, 'Added $n entr${n == 1 ? 'y' : 'ies'} to ${d == todayKey() ? 'today' : fmtDay(d)}');
            },
            child: Text(dup ? 'Add again' : 'Add to Hero Time', style: ui(15, weight: FontWeight.w600, color: AppColors.onAccent)),
          ),
        ]),
      ),
    ),
  );
}

Future<int?> _pickDay(BuildContext context, int d) async {
  final now = DateTime.now();
  final t = dayDate(d);
  final picked = await showDatePicker(
    context: context,
    initialDate: DateTime(t.year, t.month, t.day),
    firstDate: DateTime(now.year - 2),
    lastDate: DateTime(now.year, now.month, now.day),
  );
  return picked == null ? null : dayKey(picked);
}

/// Add or edit one food by hand.
Future<void> showFoodSheet(BuildContext context, {required int day, FoodItem? item}) {
  final s = StoreScope.read(context);
  final f = item?.copy() ?? FoodItem(day: day, name: '');
  String n(double v) => v == 0 ? '' : fmtG(v);
  final name = TextEditingController(text: f.name);
  final qty = TextEditingController(text: f.qty);
  final c = {
    'kcal': TextEditingController(text: n(f.kcal)),
    'p': TextEditingController(text: n(f.protein)),
    'c': TextEditingController(text: n(f.carbs)),
    'f': TextEditingController(text: n(f.fat)),
    'fb': TextEditingController(text: n(f.fiber)),
    'as': TextEditingController(text: n(f.addedSugar)),
  };
  double v(String k) => double.tryParse(c[k]!.text.replaceAll(',', '.')) ?? 0;
  Widget numField(String k, String label, String suffix) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: TextField(
            controller: c[k],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            style: ui(15),
            decoration: fieldDeco(hint: label).copyWith(suffixText: suffix, labelText: label, labelStyle: ui(13, color: AppColors.muted)),
          ),
        ),
      );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.bg,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 22 + MediaQuery.of(ctx).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(children: [
              Text(item == null ? 'Add food' : 'Edit food', style: heading(22)),
              const Spacer(),
              if (item != null)
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.clay),
                  onPressed: () {
                    s.deleteFood(item.id);
                    Navigator.pop(ctx);
                  },
                ),
            ]),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextField(
                controller: name,
                autofocus: item == null,
                style: ui(15),
                textCapitalization: TextCapitalization.sentences,
                decoration: fieldDeco(hint: 'Food, e.g. Chicken curry')),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextField(controller: qty, style: ui(15), decoration: fieldDeco(hint: 'Amount, e.g. 250 g')),
          ),
          const SizedBox(height: 10),
          Row(children: [numField('kcal', 'Calories', 'kcal'), numField('p', 'Protein', 'g')]),
          const SizedBox(height: 10),
          Row(children: [numField('c', 'Carbs', 'g'), numField('f', 'Fat', 'g')]),
          const SizedBox(height: 10),
          Row(children: [numField('fb', 'Fiber', 'g'), numField('as', 'Added sugar', 'g')]),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('Added sugar only: sugar, jaggery, honey, sweets, soft drinks. Fruit and milk sugar count as 0.',
                style: ui(11.5, color: AppColors.muted, height: 1.4)),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FilledButton(
              style: _primary(),
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                s.upsertFood(f
                  ..name = name.text.trim()
                  ..qty = qty.text.trim()
                  ..kcal = v('kcal')
                  ..protein = v('p')
                  ..carbs = v('c')
                  ..fat = v('f')
                  ..fiber = v('fb')
                  ..addedSugar = v('as'));
                HapticFeedback.lightImpact();
                Navigator.pop(ctx);
              },
              child: Text('Save', style: ui(15, weight: FontWeight.w600, color: AppColors.onAccent)),
            ),
          ),
        ]),
      ),
    ),
  );
}

/// Add or edit an activity. Picking a sport fills in an estimate from its MET
/// value, your weight and the minutes; you can change the number.
Future<void> showActivitySheet(BuildContext context, {required int day, ActivityItem? item}) {
  final s = StoreScope.read(context);
  final kg = s.weightAt(day) ?? defaultWeightKg;
  final a = item?.copy() ?? ActivityItem(day: day, name: '');
  final name = TextEditingController(text: a.name);
  final mins = TextEditingController(text: a.minutes == 0 ? '' : '${a.minutes}');
  final kcal = TextEditingController(text: a.kcal == 0 ? '' : fmtKcal(a.kcal).replaceAll(',', ''));
  double? met;
  void estimate() {
    final m = int.tryParse(mins.text) ?? 0;
    if (met != null && m > 0) kcal.text = activityKcal(met!, m, kg).round().toString();
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.bg,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text(item == null ? 'Add activity' : 'Edit activity', style: heading(22)),
              const Spacer(),
              if (item != null)
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.clay),
                  onPressed: () {
                    s.deleteActivity(item.id);
                    Navigator.pop(ctx);
                  },
                ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (n, v) in activityMets)
                ChoiceChip(
                  label: Text(n, style: ui(12.5, weight: FontWeight.w600, color: name.text == n ? AppColors.onAccent : AppColors.text)),
                  selected: name.text == n,
                  selectedColor: AppColors.text,
                  backgroundColor: AppColors.surface,
                  showCheckmark: false,
                  side: const BorderSide(color: AppColors.line),
                  onSelected: (_) => set(() {
                    name.text = n;
                    met = v;
                    if (mins.text.isEmpty) mins.text = '60';
                    estimate();
                  }),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: name,
              style: ui(15),
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => set(() => met = null),
              decoration: fieldDeco(hint: 'Activity, e.g. Swimming'),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: mins,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: ui(15),
                  onChanged: (_) => set(estimate),
                  decoration: fieldDeco(hint: 'Minutes').copyWith(suffixText: 'min'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: kcal,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: ui(15),
                  decoration: fieldDeco(hint: 'Burned').copyWith(suffixText: 'kcal'),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text('Estimate = calories above resting, from typical effort for ${fmtKg(kg)} kg. Change it if your watch says otherwise.',
                style: ui(11.5, color: AppColors.muted, height: 1.4)),
            const SizedBox(height: 14),
            FilledButton(
              style: _primary(),
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                s.upsertActivity(a
                  ..name = name.text.trim()
                  ..minutes = int.tryParse(mins.text) ?? 0
                  ..kcal = (int.tryParse(kcal.text) ?? 0).toDouble());
                HapticFeedback.lightImpact();
                Navigator.pop(ctx);
              },
              child: Text('Save', style: ui(15, weight: FontWeight.w600, color: AppColors.onAccent)),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// Set (or clear) the daily calorie goal. Empty = worked out from your weight goal.
Future<void> showCalorieGoalDialog(BuildContext context) async {
  final s = StoreScope.read(context);
  final st = s.settings;
  final auto = NutritionTargets(
    kg: s.weightAt() ?? defaultWeightKg,
    lose: st.goalLose,
    rate: st.goalRate,
    heightCm: st.heightCm,
    age: st.age,
    male: st.male,
    avgSteps: st.stepsLinked ? s.avgSteps7 : null,
  ).kcal;
  final c = TextEditingController(text: st.kcalTarget?.toString() ?? '');
  var balance = st.weekBalance;
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text('Daily calorie goal', style: heading(19)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: c,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: heading(22),
            decoration: fieldDeco(hint: fmtKcal(auto).replaceAll(',', '')).copyWith(fillColor: AppColors.bg, suffixText: 'kcal'),
          ),
          const SizedBox(height: 8),
          Text('Leave empty to use the auto goal: ${fmtKcal(auto)} kcal, from your weight goal and body.',
              style: ui(12, color: AppColors.muted, height: 1.4)),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: balance,
            activeThumbColor: AppColors.olive,
            onChanged: (v) => set(() => balance = v),
            title: Text('Balance over the week', style: ui(13.5, weight: FontWeight.w600)),
            subtitle: Text('Eat a little less after a big day, a little more after a light one.',
                style: ui(11.5, color: AppColors.muted, height: 1.35)),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: ui(14, color: AppColors.muted))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: Text('Save', style: ui(14, weight: FontWeight.w700, color: AppColors.olive))),
        ],
      ),
    ),
  );
  if (result == null) return;
  final k = int.tryParse(result);
  s.updateSettings((x) => x
    ..kcalTarget = k != null && k >= 800 && k <= 6000 ? k : null
    ..weekBalance = balance);
}

/// Age, sex, height and an optional fixed calorie target.
Future<void> showTargetsSheet(BuildContext context) {
  final s = StoreScope.read(context);
  final st = s.settings;
  final age = TextEditingController(text: st.age?.toString() ?? '');
  final height = TextEditingController(text: st.heightCm?.round().toString() ?? '');
  final kcal = TextEditingController(text: st.kcalTarget?.toString() ?? '');
  bool? male = st.male;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.bg,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Your targets', style: heading(22)),
            const SizedBox(height: 4),
            Text('Used to estimate what you burn. Weight comes from your weigh-ins, the goal from the Weight screen.',
                style: ui(12.5, color: AppColors.muted, height: 1.4)),
            const SizedBox(height: 14),
            Row(children: [
              for (final (v, l) in const [(true, 'Male'), (false, 'Female')])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(l, style: ui(13.5, weight: FontWeight.w600, color: male == v ? AppColors.onAccent : AppColors.text)),
                    selected: male == v,
                    selectedColor: AppColors.text,
                    backgroundColor: AppColors.surface,
                    showCheckmark: false,
                    side: const BorderSide(color: AppColors.line),
                    onSelected: (on) => set(() => male = on ? v : null),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: age,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: ui(15),
                  decoration: fieldDeco(hint: 'Age').copyWith(suffixText: 'yrs'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: height,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: ui(15),
                  decoration: fieldDeco(hint: 'Height').copyWith(suffixText: 'cm'),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            TextField(
              controller: kcal,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: ui(15),
              decoration: fieldDeco(hint: 'Fixed daily calories (optional)').copyWith(suffixText: 'kcal'),
            ),
            const SizedBox(height: 6),
            Text('Leave calories empty to have the app work it out from your goal.',
                style: ui(11.5, color: AppColors.muted)),
            const SizedBox(height: 14),
            FilledButton(
              style: _primary(),
              onPressed: () {
                final a = int.tryParse(age.text);
                final h = int.tryParse(height.text);
                final k = int.tryParse(kcal.text);
                s.updateSettings((x) => x
                  ..male = male
                  ..age = a != null && a >= 10 && a <= 100 ? a : null
                  ..heightCm = h != null && h >= 100 && h <= 250 ? h.toDouble() : x.heightCm
                  ..kcalTarget = k != null && k >= 800 && k <= 6000 ? k : null);
                Navigator.pop(ctx);
              },
              child: Text('Save', style: ui(15, weight: FontWeight.w600, color: AppColors.onAccent)),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// How to set up the ChatGPT project, with the instructions to copy.
Future<void> showChatGptSetup(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.bg,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Log food with ChatGPT', style: heading(22)),
          const SizedBox(height: 12),
          for (final (i, line) in const [
            'In ChatGPT, open your nutrition project and its Instructions.',
            'Paste the instructions below (tap Copy) and save.',
            'Tell it what you ate or did, like "250 g chicken curry and rice" or "badminton for an hour".',
            'Tap "Sync to Hero Time" under its table. Hero Time opens; tap Add.',
            'Link not working? Copy the reply, then tap "Paste from ChatGPT" here.',
          ].indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 22, child: Text('${i + 1}.', style: ui(13.5, weight: FontWeight.w700, color: AppColors.clay))),
                Expanded(child: Text(line, style: ui(13.5, height: 1.4))),
              ]),
            ),
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 220),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: SingleChildScrollView(
              child: Text(chatGptInstructions, style: ui(11.5, color: AppColors.muted, height: 1.4)),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: _primary(),
            onPressed: () async {
              await Clipboard.setData(const ClipboardData(text: chatGptInstructions));
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) _toast(context, 'Instructions copied. Paste them into your ChatGPT project.');
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: Text('Copy instructions', style: ui(15, weight: FontWeight.w600, color: AppColors.onAccent)),
          ),
        ]),
      ),
    ),
  );
}
