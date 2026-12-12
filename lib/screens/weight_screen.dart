import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../body.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/body_charts.dart';

/// Weight: log on any date, see the graph and how you're pacing against your goal.
class WeightScreen extends StatefulWidget {
  const WeightScreen({super.key});

  @override
  State<WeightScreen> createState() => _WeightScreenState();
}

class _WeightScreenState extends State<WeightScreen> {
  int _range = 0; // days; 0 = all (default)

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final st = s.settings;
    final today = todayKey();
    final r = WeightReport(s.weights, lose: st.goalLose, rate: st.goalRate, targetKg: st.goalTargetKg, today: today);
    final days = s.weights.keys.toList()..sort();
    final from = _range == 0 ? (days.isEmpty ? today - 30 : days.first) : today - _range + 1;
    final pts = [for (final d in days) if (d >= from) (d, s.weights[d]!)];
    final goalStart = pts.isEmpty ? from : pts.first.$1;

    return AppScaffold(
      appBar: flatAppBar('Weight'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
        children: [
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(r.latest == null ? '–' : fmtKg(r.latest!), style: heading(40, weight: FontWeight.w700)),
                const SizedBox(width: 6),
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('kg', style: ui(15, color: AppColors.muted))),
                const Spacer(),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.clay,
                    foregroundColor: AppColors.onAccent,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => showWeightSheet(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text('Log weight', style: ui(13.5, weight: FontWeight.w600, color: AppColors.onAccent)),
                ),
              ]),
              Text(r.lastDay == null ? 'No weigh-ins yet' : 'Last weigh-in ${fmtDay(r.lastDay!)}',
                  style: ui(12.5, color: AppColors.muted)),
              const SizedBox(height: 14),
              Row(children: [
                _Delta('7 days', r.change7, st.goalLose),
                _Delta('30 days', r.change30, st.goalLose),
                _Delta('Since start', r.total, st.goalLose),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('Graph', style: heading(17)),
                const Spacer(),
                for (final (v, l) in const [(30, '30D'), (90, '90D'), (0, 'All')])
                  _Pill(l, _range == v, () => setState(() => _range = v)),
              ]),
              const SizedBox(height: 14),
              if (pts.isEmpty)
                SizedBox(
                  height: 120,
                  child: Center(child: Text('Log your weight to see the graph.', style: ui(13, color: AppColors.muted))),
                )
              else
                WeightChart(
                  points: pts,
                  from: from,
                  to: today,
                  target: st.goalTargetKg,
                  goal: (d) => d < goalStart ? null : r.goalLine(goalStart, d),
                ),
              const SizedBox(height: 10),
              Row(children: [
                _Legend(AppColors.clay, 'Your weigh-ins'),
                const SizedBox(width: 14),
                _Legend(AppColors.clay.withValues(alpha: .55), 'Goal pace', dashed: true),
                if (st.goalTargetKg != null) ...[
                  const SizedBox(width: 14),
                  _Legend(AppColors.olive.withValues(alpha: .6), 'Target', dashed: true),
                ],
              ]),
            ]),
          ),
          const SectionLabel('Goal'),
          _GoalPanel(report: r),
          const SectionLabel('Analytics'),
          _AnalyticsPanel(report: r),
          SectionLabel('Log', trailing: Text('${days.length} weigh-ins', style: ui(11, color: AppColors.faint))),
          if (days.isEmpty)
            Text('Nothing logged yet.', style: ui(13, color: AppColors.muted))
          else
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(children: [
                for (final d in days.reversed.take(60))
                  ListTile(
                    dense: true,
                    title: Text(fmtDay(d), style: ui(14, weight: FontWeight.w500)),
                    subtitle: () {
                      final prev = weightOn(s.weights, d - 1);
                      if (prev == null) return null;
                      final c = s.weights[d]! - prev;
                      return Text('${fmtKg(c, sign: true)} kg', style: ui(12, color: AppColors.muted));
                    }(),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${fmtKg(s.weights[d]!)} kg', style: ui(15, weight: FontWeight.w600)),
                      IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.faint),
                        onPressed: () async {
                          if (await confirm(context, title: 'Delete this weigh-in?', body: '${fmtKg(s.weights[d]!)} kg on ${fmtDay(d)}')) {
                            s.deleteWeight(d);
                          }
                        },
                      ),
                    ]),
                    onTap: () => showWeightSheet(context, day: d),
                  ),
              ]),
            ),
        ],
      ),
    );
  }
}

class _Delta extends StatelessWidget {
  const _Delta(this.label, this.v, this.lose);
  final String label;
  final double? v;
  final bool lose;

  @override
  Widget build(BuildContext context) {
    final good = v == null || v == 0 ? null : (lose ? v! < 0 : v! > 0);
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(v == null ? '–' : '${fmtKg(v!, sign: true)} kg',
            style: ui(16,
                weight: FontWeight.w700,
                color: good == null ? AppColors.text : (good ? AppColors.olive : AppColors.clay))),
        const SizedBox(height: 2),
        Text(label, style: ui(11.5, color: AppColors.muted)),
      ]),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.on, this.onTap);
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: on ? AppColors.text : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? AppColors.text : AppColors.line),
            ),
            child: Text(label, style: ui(12, weight: FontWeight.w600, color: on ? AppColors.onAccent : AppColors.muted)),
          ),
        ),
      );
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label, {this.dashed = false});
  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        dashed
            ? Row(children: [
                for (var i = 0; i < 3; i++)
                  Container(width: 4, height: 2, margin: const EdgeInsets.only(right: 2), color: color),
              ])
            : Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: ui(11, color: AppColors.muted)),
      ]);
}

class _GoalPanel extends StatelessWidget {
  const _GoalPanel({required this.report});
  final WeightReport report;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final st = s.settings;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('I want to', style: ui(13.5, color: AppColors.muted))),
          _Pill('Lose', st.goalLose, () => s.updateSettings((x) => x.goalLose = true)),
          _Pill('Gain', !st.goalLose, () => s.updateSettings((x) => x.goalLose = false)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Text('Rate', style: ui(13.5, color: AppColors.muted))),
          for (final v in const [0.25, 0.5, 0.75, 1.0])
            _Pill('${v == 0.25 || v == 0.75 ? v.toString() : v.toStringAsFixed(1)} kg', st.goalRate == v,
                () => s.updateSettings((x) => x.goalRate = v)),
        ]),
        const SizedBox(height: 6),
        const Divider(color: AppColors.line),
        _NumRow(
          label: 'Target weight',
          value: st.goalTargetKg == null ? 'Not set' : '${fmtKg(st.goalTargetKg!)} kg',
          onTap: () async {
            final v = await _askNumber(context, 'Target weight (kg)', st.goalTargetKg, allowClear: true);
            if (v != null) s.updateSettings((x) => x.goalTargetKg = v.isNaN ? null : v);
          },
        ),
        _NumRow(
          label: 'Height',
          value: st.heightCm == null ? 'Not set' : '${st.heightCm!.round()} cm',
          hint: 'Sharpens calorie estimates',
          onTap: () async {
            final v = await _askNumber(context, 'Height (cm)', st.heightCm, allowClear: true);
            if (v != null) s.updateSettings((x) => x.heightCm = v.isNaN ? null : v);
          },
        ),
        if (report.toGo != null) ...[
          const SizedBox(height: 8),
          Text(
            report.toGo == 0
                ? "You've reached your target. Set a new one or switch to holding steady."
                : '${fmtKg(report.toGo!)} kg to go. At ${fmtKg(st.goalRate)} kg a week that is ${fmtDay(report.goalEta!)}'
                    '${report.trendEta != null ? '; at your current trend, ${fmtDay(report.trendEta!)}' : ''}.',
            style: ui(13, color: AppColors.text, height: 1.45),
          ),
        ],
      ]),
    );
  }
}

class _NumRow extends StatelessWidget {
  const _NumRow({required this.label, required this.value, required this.onTap, this.hint});
  final String label, value;
  final String? hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: ui(14, weight: FontWeight.w500)),
                if (hint != null) Text(hint!, style: ui(11.5, color: AppColors.faint)),
              ]),
            ),
            Text(value, style: ui(14, color: AppColors.muted)),
            const Icon(Icons.chevron_right_rounded, color: AppColors.faint),
          ]),
        ),
      );
}

class _AnalyticsPanel extends StatelessWidget {
  const _AnalyticsPanel({required this.report});
  final WeightReport report;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final st = s.settings;
    final r = report;
    final weeks = bodyWeeks(steps: s.steps, weights: s.weights, gymDays: s.gymDays, count: 6).reversed.toList();
    final want = st.goalLose ? -st.goalRate : st.goalRate;
    final paceColor = switch (r.pace) {
      Pace.ahead || Pace.onTrack => AppColors.olive,
      Pace.behind => AppColors.warn,
      Pace.wrongWay => AppColors.clay,
      Pace.unknown => AppColors.muted,
    };
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.perWeek == null ? '–' : '${fmtKg(r.perWeek!, sign: true)} kg/wk', style: heading(22)),
              Text('Your trend (4 weeks)', style: ui(11.5, color: AppColors.muted)),
            ]),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${fmtKg(want, sign: true)} kg/wk', style: heading(22)),
              Text('Your goal', style: ui(11.5, color: AppColors.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: paceColor.withValues(alpha: .12), borderRadius: BorderRadius.circular(999)),
          child: Text(r.paceText, style: ui(12, weight: FontWeight.w700, color: paceColor)),
        ),
        const SizedBox(height: 16),
        Text('Week by week', style: ui(13, weight: FontWeight.w600)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(flex: 4, child: Text('Week of', style: ui(11, color: AppColors.faint))),
          Expanded(flex: 3, child: Text('Avg steps', textAlign: TextAlign.right, style: ui(11, color: AppColors.faint))),
          Expanded(flex: 2, child: Text('Gym', textAlign: TextAlign.right, style: ui(11, color: AppColors.faint))),
          Expanded(flex: 3, child: Text('Weight', textAlign: TextAlign.right, style: ui(11, color: AppColors.faint))),
        ]),
        for (final w in weeks)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Expanded(flex: 4, child: Text(fmtDay(w.start).split(', ').last, style: ui(13))),
              Expanded(
                  flex: 3,
                  child: Text(w.avgSteps == null ? '–' : fmtSteps(w.avgSteps!), textAlign: TextAlign.right, style: ui(13))),
              Expanded(flex: 2, child: Text('${w.gymDays}', textAlign: TextAlign.right, style: ui(13))),
              Expanded(
                flex: 3,
                child: Text(
                  w.change == null ? '–' : fmtKg(w.change!, sign: true),
                  textAlign: TextAlign.right,
                  style: ui(13,
                      weight: FontWeight.w600,
                      color: w.change == null || w.change == 0
                          ? AppColors.text
                          : ((st.goalLose ? w.change! < 0 : w.change! > 0) ? AppColors.olive : AppColors.clay)),
                ),
              ),
            ]),
          ),
        const SizedBox(height: 12),
        Text('Claude reads these patterns for your Analysis and Actions tabs.', style: ui(11.5, color: AppColors.faint)),
      ]),
    );
  }
}

/// Returns a number, double.nan for "clear", or null when cancelled.
Future<double?> _askNumber(BuildContext context, String title, double? current, {bool allowClear = false}) {
  final c = TextEditingController(text: current == null ? '' : fmtKg(current));
  return showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title, style: heading(19)),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: fieldDeco(),
      ),
      actions: [
        if (allowClear && current != null)
          TextButton(onPressed: () => Navigator.pop(ctx, double.nan), child: const Text('Clear')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            final v = double.tryParse(c.text.replaceAll(',', '.'));
            if (v != null && v > 0) Navigator.pop(ctx, v);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

/// Bottom sheet to log a weight for today or any chosen date.
Future<void> showWeightSheet(BuildContext context, {int? day}) {
  final s = StoreScope.read(context);
  var d = day ?? todayKey();
  final c = TextEditingController(text: () {
    final v = s.weights[d] ?? s.weightAt();
    return v == null ? '' : fmtKg(v);
  }());
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.bg,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Log weight', style: heading(22)),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () async {
                final now = DateTime.now();
                final t = dayDate(d);
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: DateTime(t.year, t.month, t.day),
                  firstDate: DateTime(now.year - 3),
                  lastDate: DateTime(now.year, now.month, now.day),
                );
                if (picked != null) {
                  set(() {
                    d = dayKey(picked);
                    final v = s.weights[d];
                    if (v != null) c.text = fmtKg(v);
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(children: [
                  const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.muted),
                  const SizedBox(width: 10),
                  Expanded(child: Text(d == todayKey() ? 'Today · ${fmtDay(d)}' : fmtDay(d), style: ui(15))),
                  Text('Change', style: ui(13, weight: FontWeight.w600, color: AppColors.clay)),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              style: heading(24),
              decoration: fieldDeco(hint: 'e.g. 82.4').copyWith(suffixText: 'kg'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.text,
                foregroundColor: AppColors.onAccent,
                minimumSize: const Size.fromHeight(50),
                shape: const StadiumBorder(),
              ),
              onPressed: () {
                final v = double.tryParse(c.text.replaceAll(',', '.'));
                if (v == null || v < 20 || v > 400) return;
                s.logWeight(d, v);
                HapticFeedback.lightImpact();
                Navigator.pop(ctx);
              },
              child: Text('Save', style: ui(15, weight: FontWeight.w600, color: AppColors.onAccent)),
            ),
          ],
        ),
      ),
    ),
  );
}
