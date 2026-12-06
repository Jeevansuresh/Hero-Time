import 'package:flutter/material.dart';

import '../awareness.dart';
import '../coach.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'root_shell.dart';

/// Insights: straight talk from your log. What's slipping, what it costs you,
/// what to do today, and what your three daily reminders will say.
class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([Coach.brief, Coach.busy, Coach.error]),
      builder: (context, _) => _body(context, s),
    );
  }

  Widget _body(BuildContext context, AppStore s) {
    final a = Awareness(s);
    final b = Coach.brief.value;
    final today = b?.remindersFor(todayKey());
    final st = s.settings;
    const labels = ['MORNING BRIEF', 'MIDDAY CHECK', 'NIGHT VERDICT'];

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
          children: [
            Text('INSIGHTS', style: heading(18).copyWith(letterSpacing: 3)),
            const SizedBox(height: 3),
            Text('Written by Claude from your log', style: ui(12.5, color: AppColors.muted)),
            const SizedBox(height: 16),
            if (s.habits.isEmpty)
              Center(child: Text('Add a mission on Home first.', style: ui(14, color: AppColors.muted)))
            else ...[
              _Status(brief: b, onRetry: () => Coach.refresh(s, force: true)),
              if (b != null) _Verdict(title: b.verdict.title, body: b.verdict.body, ok: a.fix.isEmpty),
              if (a.fix.isNotEmpty) ...[
                _Label('FIX THIS', trailing: '${a.fix.length} thing${a.fix.length == 1 ? '' : 's'}', bad: true),
                for (final r in a.fix) _ReadCard(r: r, ai: b?.cards[r.h.id]),
              ],
              if (a.keep.isNotEmpty) ...[
                const _Label('KEEP GOING'),
                for (final r in a.keep) _ReadCard(r: r, ai: b?.cards[r.h.id]),
              ],
              _Label('YOUR REMINDERS', trailing: st.reminderOn ? 'today' : 'off'),
              if (today == null)
                Text('Claude writes these once your API key is set in Settings.',
                    style: ui(13, color: AppColors.muted, height: 1.45))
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
                child: Text('Change times in Settings · Claude rewrites these every time you log',
                    style: ui(12, color: AppColors.faint, height: 1.4)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shows whether Claude is writing, failed, or needs a key.
class _Status extends StatelessWidget {
  const _Status({required this.brief, required this.onRetry});
  final Brief? brief;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: Coach.apiKey(),
      builder: (context, snap) {
        String? text;
        var retry = false;
        if (snap.connectionState == ConnectionState.done && snap.data == null) {
          text = 'Add your Claude API key in Settings and Claude will write your Insights and reminders.';
        } else if (Coach.busy.value) {
          text = brief == null ? 'Claude is reading your log…' : 'Claude is updating this from your latest log…';
        } else if (Coach.error.value != null) {
          text = Coach.error.value;
          retry = true;
        } else if (brief != null && !brief!.isToday) {
          text = "This is from an earlier day. Claude will rewrite it shortly.";
          retry = true;
        }
        if (text == null) return const SizedBox.shrink();
        return GestureDetector(
          onTap: retry ? onRetry : () => RootShell.goTo(context, 3),
          child: Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.cardHi,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(children: [
              if (Coach.busy.value) ...[
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.green)),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(text, style: ui(13, color: AppColors.muted, height: 1.4))),
              if (retry) Text('Retry', style: ui(13, weight: FontWeight.w700, color: AppColors.green)),
            ]),
          ),
        );
      },
    );
  }
}

String _fmt(int h, int m) {
  final p = h >= 12 ? 'PM' : 'AM';
  final hh = h % 12 == 0 ? 12 : h % 12;
  return '$hh:${m.toString().padLeft(2, '0')} $p';
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.trailing, this.bad = false});
  final String text;
  final String? trailing;
  final bool bad;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 26, 0, 12),
        child: Row(children: [
          Container(
            width: 16,
            height: 3,
            decoration: BoxDecoration(color: bad ? AppColors.danger : AppColors.green, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 10),
          Text(text, style: eyebrow(size: 11).copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.8)),
          const Spacer(),
          if (trailing != null) Text(trailing!, style: ui(11.5, color: AppColors.faint)),
        ]),
      );
}

class _Verdict extends StatelessWidget {
  const _Verdict({required this.title, required this.body, required this.ok});
  final String title, body;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final c = ok ? AppColors.green : AppColors.danger;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.withValues(alpha: .3)),
        gradient: RadialGradient(
          center: const Alignment(1, -1),
          radius: 1.3,
          colors: [c.withValues(alpha: .12), AppColors.card],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text("TODAY'S VERDICT", style: eyebrow(size: 10, color: c).copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.8)),
        const SizedBox(height: 10),
        Text(title, style: ui(21, weight: FontWeight.w700, height: 1.3)),
        const SizedBox(height: 10),
        Text(body, style: ui(14, color: const Color(0xFFC9D3CB), height: 1.5)),
      ]),
    );
  }
}

class _ReadCard extends StatelessWidget {
  const _ReadCard({required this.r, this.ai});
  final Read r;
  final MissionCard? ai;

  @override
  Widget build(BuildContext context) {
    final h = r.h;
    final color = Color(h.color);
    final crit = r.severity >= 3;
    final edge = r.bad ? (crit ? AppColors.danger : const Color(0xFFFFB020)) : AppColors.green;
    final (chipText, chipColor) = switch (h.priority) {
      MissionPriority.critical => ('NON-NEGOTIABLE', AppColors.danger),
      MissionPriority.important => ('IMPORTANT', const Color(0xFFFFB020)),
      MissionPriority.lighter => ('LIGHTER', AppColors.muted),
    };
    final days = <String>[];
    for (var i = 6; i >= 0; i--) {
      days.add(weekdayShort[dayDate(todayKey() - i).weekday - 1][0]);
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: edge.withValues(alpha: r.bad ? .3 : .22)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [edge.withValues(alpha: .07), AppColors.card],
          stops: const [0, .6],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(13)),
            child: Text(h.emoji, style: const TextStyle(fontSize: 19)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(h.name, style: ui(14, weight: FontWeight.w600, color: AppColors.muted))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: chipColor.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: chipColor.withValues(alpha: .3)),
            ),
            child: Text(chipText, style: eyebrow(size: 9, color: chipColor).copyWith(fontWeight: FontWeight.w700)),
          ),
        ]),
        if (ai != null) ...[
          const SizedBox(height: 14),
          Text(ai!.headline, style: ui(r.bad ? 18.5 : 16.5, weight: FontWeight.w800, height: 1.3)),
          const SizedBox(height: 8),
          Text(ai!.body, style: ui(14, color: const Color(0xFFC9D3CB), height: 1.5)),
        ],
        if (r.bad && h.why.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('You said: “${h.why.trim()}”', style: ui(13, color: AppColors.muted, height: 1.45)),
        ],
        if (ai != null && ai!.act.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .32),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('TODAY  ', style: ui(13.5, weight: FontWeight.w800, color: AppColors.green)),
              Expanded(child: Text(ai!.act, style: ui(13.5, height: 1.45))),
            ]),
          ),
        ],
        const SizedBox(height: 14),
        Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2.5),
                child: Column(children: [
                  Text(days[i], style: ui(9.5, color: AppColors.faint)),
                  const SizedBox(height: 4),
                  Container(
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: switch (r.week[i]) {
                        true => color,
                        false => AppColors.danger.withValues(alpha: .15),
                        null => const Color(0xFF141C17),
                      },
                    ),
                    child: Text(
                      switch (r.week[i]) { true => '✓', false => '✕', null => '' },
                      style: ui(11,
                          weight: FontWeight.w800,
                          color: r.week[i] == true ? const Color(0xFF0B0F05) : AppColors.danger),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }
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
            Text('● $time · $label${on ? '' : ' · OFF'}',
                style: eyebrow(size: 10, color: AppColors.green).copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1F1C),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF2A332D)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ui(14, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(body, style: ui(13.5, color: const Color(0xFFD5DCD6), height: 1.45)),
              ]),
            ),
          ]),
        ),
      );
}
