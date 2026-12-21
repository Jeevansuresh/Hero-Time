import 'package:flutter/material.dart';

import '../body.dart';
import '../models.dart';
import '../steps.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/body_charts.dart';
import '../widgets/charts.dart';

/// Steps from Health Connect: today, the last few weeks, and approximate calories.
class StepsScreen extends StatefulWidget {
  const StepsScreen({super.key});

  @override
  State<StepsScreen> createState() => _StepsScreenState();
}

class _StepsScreenState extends State<StepsScreen> {
  int _range = 14;
  int? _sel; // day picked on the chart (null = today)
  int _listDays = 14;
  String? _msg;

  Future<void> _connect(AppStore s) async {
    final r = await StepSync.connect(s);
    if (mounted) setState(() => _msg = r);
  }

  Future<void> _sync(AppStore s) async {
    final r = await StepSync.sync(s);
    if (mounted) setState(() => _msg = r);
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final st = s.settings;
    final today = todayKey();
    final kg = s.weightAt() ?? defaultWeightKg;
    final now = s.steps[today] ?? 0;
    int kcal(int n) => stepKcal(n, kg, heightCm: st.heightCm);

    int? avg(int from, int to) {
      final v = [for (var d = from; d <= to; d++) if ((s.steps[d] ?? 0) > 0) s.steps[d]!];
      return v.isEmpty ? null : (v.reduce((a, b) => a + b) / v.length).round();
    }

    final days = [for (var d = today - _range + 1; d <= today; d++) d];
    final sel = _sel != null && _sel! >= days.first ? _sel! : today;
    final selSteps = s.steps[sel];
    final oldest = s.steps.keys.isEmpty ? today : s.steps.keys.reduce((a, b) => a < b ? a : b);
    final best = s.steps.entries.fold<MapEntry<int, int>?>(null, (b, e) => b == null || e.value > b.value ? e : b);
    final week = [for (var d = today - 6; d <= today; d++) s.steps[d] ?? 0].fold<int>(0, (a, b) => a + b);
    final hitGoal = [for (var d = today - 29; d < today; d++) if ((s.steps[d] ?? 0) >= st.stepGoal) d].length;
    final synced = s.stepsSyncedAt;

    return AppScaffold(
      appBar: flatAppBar('Steps', actions: [
        if (st.stepsLinked)
          ValueListenableBuilder<bool>(
            valueListenable: StepSync.busy,
            builder: (_, busy, __) => IconButton(
              tooltip: 'Sync now',
              onPressed: busy ? null : () => _sync(s),
              icon: busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.clay))
                  : const Icon(Icons.sync_rounded),
            ),
          ),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
        children: [
          if (!st.stepsLinked) ...[
            Panel(
              glow: AppColors.claySoft,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Connect your steps', style: heading(22)),
                const SizedBox(height: 8),
                Text(
                  "Hero Time reads your daily step count from Health Connect, Android's shared health store. "
                  'It syncs when you open the app and again every night at 11:59 PM.',
                  style: ui(13.5, height: 1.5),
                ),
                const SizedBox(height: 12),
                Text('On a OnePlus phone, first let OHealth share steps:', style: ui(13, weight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  '1. Open OHealth, go to Me › Settings › Data sharing (or Health Connect).\n'
                  '2. Turn on Health Connect and allow it to write Steps.\n'
                  '3. Come back here and tap Connect.',
                  style: ui(13, color: AppColors.muted, height: 1.55),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.text,
                    minimumSize: const Size.fromHeight(48),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => _connect(s),
                  child: Text('Connect Health Connect', style: ui(14.5, weight: FontWeight.w600, color: AppColors.onAccent)),
                ),
              ]),
            ),
          ] else ...[
            Panel(
              child: Row(children: [
                Ring(
                  value: now / st.stepGoal,
                  size: 104,
                  stroke: 10,
                  color: now >= st.stepGoal ? AppColors.olive : AppColors.clay,
                  child: Text('${(now / st.stepGoal * 100).clamp(0, 999).round()}%', style: heading(20)),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Today', style: ui(12.5, color: AppColors.muted)),
                    Text(fmtSteps(now), style: heading(34, weight: FontWeight.w700)),
                    Text('≈ ${fmtSteps(kcal(now))} kcal · goal ${fmtSteps(st.stepGoal)}', style: ui(12.5, color: AppColors.muted)),
                    const SizedBox(height: 6),
                    Text(
                      synced == null
                          ? 'Not synced yet'
                          : 'Synced ${synced.hour.toString().padLeft(2, '0')}:${synced.minute.toString().padLeft(2, '0')}'
                              '${dayKey(synced) == today ? '' : ' on ${fmtDay(dayKey(synced))}'}',
                      style: ui(11.5, color: AppColors.faint),
                    ),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text('Daily steps', style: heading(17)),
                  const Spacer(),
                  for (final v in const [7, 14, 30])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: GestureDetector(
                        onTap: () => setState(() => _range = v),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: _range == v ? AppColors.text : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: _range == v ? AppColors.text : AppColors.line),
                          ),
                          child: Text('${v}D',
                              style: ui(12, weight: FontWeight.w600, color: _range == v ? AppColors.onAccent : AppColors.muted)),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                // Readout for the tapped day.
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(sel == today ? 'Today · ${fmtDay(sel)}' : fmtDay(sel), style: ui(12, color: AppColors.muted)),
                      Text(selSteps == null ? 'No data' : '${fmtSteps(selSteps)} steps',
                          style: heading(20, weight: FontWeight.w700)),
                    ]),
                  ),
                  if (selSteps != null)
                    Text(
                      '≈ ${fmtSteps(kcal(selSteps))} kcal · ${selSteps >= st.stepGoal ? 'goal hit' : '${(selSteps / st.stepGoal * 100).round()}% of goal'}',
                      style: ui(12, weight: FontWeight.w600, color: selSteps >= st.stepGoal ? AppColors.olive : AppColors.clay),
                    ),
                ]),
                const SizedBox(height: 10),
                StepBars(
                  days: days,
                  values: [for (final d in days) s.steps[d]],
                  goal: st.stepGoal,
                  selected: sel,
                  onSelect: (d) => setState(() => _sel = d),
                ),
                const SizedBox(height: 6),
                Text('Tap or slide across the bars to see any day.', style: ui(11.5, color: AppColors.faint)),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              _Tile('7-day avg', avg(today - 7, today - 1)),
              const SizedBox(width: 10),
              _Tile('30-day avg', avg(today - 30, today - 1)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _Tile('This week', null, text: '≈ ${fmtSteps(kcal(week))} kcal', sub: '${fmtKg(kcal(week) / kcalPerKg)} kg of fat'),
              const SizedBox(width: 10),
              _Tile('Goal hit', null, text: '$hitGoal of 30', sub: best == null ? '' : 'Best ${fmtSteps(best.value)}'),
            ]),
            SectionLabel('Day by day',
                trailing: GestureDetector(
                  onTap: () => StepSync.sync(s, days: 30),
                  child: Text('Re-sync 30 days', style: ui(13, weight: FontWeight.w600, color: AppColors.clay)),
                )),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(children: [
                for (var d = today; d > today - _listDays && d >= oldest; d--)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    title: Text(d == today ? 'Today' : (d == today - 1 ? 'Yesterday' : fmtDay(d)),
                        style: ui(14, weight: FontWeight.w600)),
                    subtitle: s.steps[d] == null
                        ? Text('No data', style: ui(12, color: AppColors.faint))
                        : Text('≈ ${fmtSteps(kcal(s.steps[d]!))} kcal', style: ui(12, color: AppColors.muted)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(s.steps[d] == null ? '–' : fmtSteps(s.steps[d]!), style: ui(14.5, weight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      Icon(
                        (s.steps[d] ?? 0) >= st.stepGoal ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                        size: 18,
                        color: (s.steps[d] ?? 0) >= st.stepGoal ? AppColors.olive : AppColors.line,
                      ),
                    ]),
                  ),
                if (today - _listDays >= oldest)
                  TextButton(
                    onPressed: () => setState(() => _listDays += 30),
                    child: Text('Show older days', style: ui(13.5, weight: FontWeight.w600, color: AppColors.clay)),
                  ),
              ]),
            ),
            const SectionLabel('Settings'),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(children: [
                ListTile(
                  title: Text('Daily step goal', style: ui(14, weight: FontWeight.w500)),
                  trailing: Text(fmtSteps(st.stepGoal), style: ui(14, color: AppColors.muted)),
                  onTap: () async {
                    final v = await promptText(context, title: 'Daily step goal', initial: '${st.stepGoal}');
                    final n = int.tryParse((v ?? '').replaceAll(RegExp(r'[^0-9]'), ''));
                    if (n != null && n >= 1000) s.updateSettings((x) => x.stepGoal = n.clamp(1000, 50000));
                  },
                ),
                ListTile(
                  title: Text('Calories use', style: ui(14, weight: FontWeight.w500)),
                  subtitle: Text(
                      '${fmtKg(kg)} kg${s.weightAt() == null ? ' (default, log your weight)' : ''}'
                      '${st.heightCm == null ? '' : ' · ${st.heightCm!.round()} cm'} · about 0.6 kcal per kg per km',
                      style: ui(12, color: AppColors.muted)),
                ),
                ListTile(
                  title: Text('Reconnect / fix permissions', style: ui(14, weight: FontWeight.w500)),
                  onTap: () => _connect(s),
                ),
                ListTile(
                  title: Text('Stop syncing steps', style: ui(14, weight: FontWeight.w500, color: AppColors.clay)),
                  onTap: () => s.updateSettings((x) => x.stepsLinked = false),
                ),
              ]),
            ),
          ],
          ValueListenableBuilder<String?>(
            valueListenable: StepSync.error,
            builder: (_, err, __) {
              final m = _msg ?? err;
              if (m == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(m, style: ui(13, color: AppColors.clay, height: 1.4)),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, {this.text, this.sub});
  final String label;
  final int? value;
  final String? text, sub;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Panel(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: ui(12, color: AppColors.muted)),
            const SizedBox(height: 4),
            Text(text ?? (value == null ? '–' : fmtSteps(value!)), style: heading(20)),
            if (sub != null && sub!.isNotEmpty) Text(sub!, style: ui(11.5, color: AppColors.faint)),
          ]),
        ),
      );
}
