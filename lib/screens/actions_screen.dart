import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../body.dart';
import '../coach.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'coach_widgets.dart';
import 'root_shell.dart';
import 'steps_screen.dart';
import 'weight_screen.dart';

/// Actions: what to do about it, written by Claude from what it sees in your log.
/// Tick them off as you go (ticks reset each day).
class ActionsScreen extends StatefulWidget {
  const ActionsScreen({super.key});

  @override
  State<ActionsScreen> createState() => _ActionsScreenState();
}

class _ActionsScreenState extends State<ActionsScreen> {
  static const _key = 'actions_done_v1';
  Set<String> _done = {};
  int _day = todayKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return;
    final j = jsonDecode(raw) as Map;
    if ((j['day'] as num?)?.toInt() == todayKey() && mounted) {
      setState(() => _done = {for (final t in (j['done'] as List)) '$t'});
    }
  }

  Future<void> _toggle(String title) async {
    HapticFeedback.selectionClick();
    setState(() => _done.contains(title) ? _done.remove(title) : _done.add(title));
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode({'day': todayKey(), 'done': _done.toList()}));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    if (_day != todayKey()) {
      _day = todayKey();
      _done = {};
    }
    return CoachBuilder(builder: (context, b) {
      const order = ['Now', 'Today', 'Tonight', 'This week'];
      final all = b?.actions ?? const <CoachAction>[];
      final focus = all.isEmpty ? null : all.first;
      final groups = <String, List<CoachAction>>{};
      for (final a in all.skip(1)) {
        groups.putIfAbsent(order.contains(a.when) ? a.when : 'Today', () => []).add(a);
      }
      final total = b?.actions.length ?? 0;
      final ticked = b?.actions.where((a) => _done.contains(a.title)).length ?? 0;
      final today = b?.remindersFor(todayKey());
      final st = s.settings;
      const labels = ['MORNING BRIEF', 'MIDDAY CHECK', 'NIGHT VERDICT'];

      return AppScaffold(
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
            children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Actions', style: heading(28)),
                    const SizedBox(height: 3),
                    Text('What to do next, written by Claude', style: ui(12.5, color: AppColors.muted)),
                  ]),
                ),
                if (total > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: ticked == total ? AppColors.oliveSoft : AppColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Text('$ticked / $total done',
                        style: ui(12.5, weight: FontWeight.w700, color: ticked == total ? AppColors.olive : AppColors.text)),
                  ),
              ]),
              const SizedBox(height: 16),
              const CoachStatus(),
              if (focus != null) _Focus(a: focus, done: _done.contains(focus.title), onTap: () => _toggle(focus.title)),
              const BarLabel('TODAY AT A GLANCE'),
              const _Glance(),
              for (final w in order)
                if (groups[w] != null) ...[
                  BarLabel(w.toUpperCase(), color: w == 'Now' ? AppColors.clay : AppColors.olive),
                  for (final a in groups[w]!) _ActionCard(a: a, done: _done.contains(a.title), onTap: () => _toggle(a.title)),
                ],
              BarLabel('YOUR REMINDERS', trailing: st.reminderOn ? 'today' : 'off'),
              if (today == null)
                Text('Claude writes these once your API key is set in Settings.', style: ui(13, color: AppColors.muted, height: 1.45))
              else
                for (var i = 0; i < 3; i++)
                  _Notif(
                    time: _fmt(st.slots[i].hour, st.slots[i].minute),
                    label: labels[i],
                    title: today[i].title,
                    body: today[i].body,
                    on: st.reminderOn && st.slots[i].on,
                  ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => RootShell.goTo(context, 3),
                child: Text('Change times in Settings · Claude rewrites all of this when you open the app',
                    style: ui(12, color: AppColors.faint, height: 1.4)),
              ),
            ],
          ),
        ),
      );
    });
  }
}

String _fmt(int h, int m) {
  final p = h >= 12 ? 'PM' : 'AM';
  final hh = h % 12 == 0 ? 12 : h % 12;
  return '$hh:${m.toString().padLeft(2, '0')} $p';
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.a, required this.done, required this.onTap});
  final CoachAction a;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Panel(
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          child: Opacity(
            opacity: done ? .55 : 1,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 26,
                height: 26,
                margin: const EdgeInsets.only(top: 1, right: 12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? AppColors.olive : Colors.transparent,
                  border: Border.all(color: done ? AppColors.olive : AppColors.line, width: 2),
                ),
                child: done ? const Icon(Icons.check_rounded, size: 16, color: AppColors.onAccent) : null,
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.title,
                      style: ui(15.5, weight: FontWeight.w700, height: 1.3)
                          .copyWith(decoration: done ? TextDecoration.lineThrough : null)),
                  if (a.detail.trim().isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(a.detail, style: ui(13.5, height: 1.45, color: AppColors.text)),
                  ],
                  const SizedBox(height: 10),
                  AreaChip(area: a.area),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class _Notif extends StatelessWidget {
  const _Notif({required this.time, required this.label, required this.title, required this.body, required this.on});
  final String time, label, title, body;
  final bool on;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: on ? 1 : .45,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('● $time · $label${on ? '' : ' · OFF'}', style: eyebrow(size: 10, color: AppColors.olive).copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ui(14, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(body, style: ui(13.5, color: AppColors.text, height: 1.45)),
              ]),
            ),
          ]),
        ),
      );
}

/// The one action that matters most today.
class _Focus extends StatelessWidget {
  const _Focus({required this.a, required this.done, required this.onTap});
  final CoachAction a;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: done ? AppColors.oliveSoft : AppColors.claySoft, borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(done ? 'DONE' : 'TOP PRIORITY · ${a.when.toUpperCase()}',
                  style: eyebrow(size: 10, color: done ? AppColors.olive : AppColors.clay)
                      .copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.6)),
              const Spacer(),
              Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  color: done ? AppColors.olive : AppColors.clay, size: 24),
            ]),
            const SizedBox(height: 10),
            Text(a.title,
                style: heading(23).copyWith(decoration: done ? TextDecoration.lineThrough : null)),
            if (a.detail.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(a.detail, style: ui(14, height: 1.5)),
            ],
          ]),
        ),
      );
}

/// The numbers that matter today, each opening its own screen.
class _Glance extends StatelessWidget {
  const _Glance();

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final st = s.settings;
    final t = todayKey();
    final left = s.pendingToday.length;
    final steps = s.steps[t];
    final gyms = s.habits.where(isGymHabit).toList();
    final ws = weekStartOf(t);
    final gymWeek = s.gymDays.where((d) => d >= ws && d <= t).length;
    final gymTarget = gyms.isEmpty ? null : gyms.map((h) => h.target).reduce((a, b) => a > b ? a : b);
    final r = WeightReport(s.weights, lose: st.goalLose, rate: st.goalRate, targetKg: st.goalTargetKg, today: t);
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    Widget tile(String label, String value, String sub, {bool good = false, VoidCallback? onTap}) => Expanded(
          child: Panel(
            onTap: onTap,
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: ui(12, color: AppColors.muted)),
              const SizedBox(height: 4),
              Text(value, style: heading(21, weight: FontWeight.w700, color: good ? AppColors.olive : AppColors.text)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: ui(11.5, color: AppColors.muted)),
            ]),
          ),
        );

    return Column(children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tile('Habits left today', '$left', left == 0 ? 'all logged' : 'of ${s.habits.length}',
              good: left == 0, onTap: () => RootShell.goTo(context, 0)),
          const SizedBox(width: 10),
          tile('Steps today', st.stepsLinked ? fmtSteps(steps ?? 0) : '–',
              st.stepsLinked ? 'goal ${fmtSteps(st.stepGoal)}' : 'tap to connect',
              good: (steps ?? 0) >= st.stepGoal, onTap: () => open(const StepsScreen())),
        ]),
      ),
      const SizedBox(height: 10),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tile('Gym this week', '$gymWeek${gymTarget == null ? '' : ' / $gymTarget'}', 'sessions since Monday',
              good: gymTarget != null && gymWeek >= gymTarget),
          const SizedBox(width: 10),
          tile('Weight', r.latest == null ? '–' : '${fmtKg(r.latest!)} kg',
              r.perWeek == null ? 'log to see your trend' : '${fmtKg(r.perWeek!, sign: true)} kg/wk · ${r.paceText.toLowerCase()}',
              good: r.pace == Pace.onTrack || r.pace == Pace.ahead, onTap: () => open(const WeightScreen())),
        ]),
      ),
    ]);
  }
}
