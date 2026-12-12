import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../coach.dart';
import '../models.dart';
import '../notifications.dart';
import '../sfx.dart';
import '../store.dart';
import '../theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.inTab = false});

  /// Shown as a tab (no back arrow, room for the tab bar) rather than pushed.
  final bool inTab;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final st = s.settings;

    void toast(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));

    return AppScaffold(
      appBar: inTab
          ? flatAppBar('Settings', titleWidget: Text('Settings', style: heading(26)))
          : flatAppBar('Settings'),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, inTab ? 110 : 48),
        children: [
          const SectionLabel('Reminders'),
          _Group(children: [
            _Switch(
              title: 'Daily reminders',
              subtitle: 'Straight talk from your log, three times a day',
              value: st.reminderOn,
              onChanged: (v) async {
                if (v) await Reminders.requestPermission();
                s.updateSettings((x) => x.reminderOn = v);
              },
            ),
            for (var i = 0; i < 3; i++)
              _Tile(
                title: const ['Morning brief', 'Midday check', 'Night verdict'][i],
                subtitle: const ['What to fix today', 'Hold the line on temptations', 'Log your day, honest verdict'][i],
                enabled: st.reminderOn,
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  GestureDetector(
                    onTap: !st.reminderOn
                        ? null
                        : () async {
                            final picked = await showTimePicker(
                                context: context, initialTime: TimeOfDay(hour: st.slots[i].hour, minute: st.slots[i].minute));
                            if (picked != null) {
                              s.updateSettings((x) {
                                x.slots[i].hour = picked.hour;
                                x.slots[i].minute = picked.minute;
                              });
                            }
                          },
                    child: Text(TimeOfDay(hour: st.slots[i].hour, minute: st.slots[i].minute).format(context),
                        style: ui(15, weight: FontWeight.w700, color: st.slots[i].on ? AppColors.green : AppColors.faint)),
                  ),
                  const SizedBox(width: 6),
                  Switch(
                    value: st.slots[i].on,
                    activeTrackColor: AppColors.green,
                    onChanged: st.reminderOn ? (v) => s.updateSettings((x) => x.slots[i].on = v) : null,
                  ),
                ]),
              ),
            _Switch(
              title: 'Skip the night one if logged',
              subtitle: 'No night ping once every habit is logged',
              value: st.skipIfLogged,
              onChanged: st.reminderOn ? (v) => s.updateSettings((x) => x.skipIfLogged = v) : null,
            ),
            _Tile(
              title: 'Send a test notification',
              trailing: const Icon(Icons.notifications_active_outlined, size: 20, color: AppColors.muted),
              onTap: () async {
                await Reminders.requestPermission();
                await Reminders.showTest();
              },
            ),
            _Tile(
              title: 'Test a reminder in 1 minute',
              subtitle: 'Close the app and wait. If nothing arrives, your phone is blocking reminders',
              trailing: const Icon(Icons.alarm_rounded, size: 20, color: AppColors.muted),
              onTap: () async {
                await Reminders.requestPermission();
                final ok = await Reminders.testInOneMinute();
                toast(ok ? 'Scheduled. Close the app; it should arrive in about a minute.' : "Couldn't schedule it. Check notification permission.");
              },
            ),
          ]),
          const SectionLabel('AI coach'),
          const _Group(children: [_ApiKeyTile(), _UsageTile()]),
          const SectionLabel('Personal'),
          _Group(children: [
            _Tile(
              title: 'Your name',
              subtitle: 'Used in greetings and by the coach',
              trailing: Text(st.petName.isEmpty ? 'Not set' : st.petName, style: ui(14, color: AppColors.muted)),
              onTap: () async {
                final n = await promptText(context, title: 'Your name', initial: st.petName, hint: 'First name');
                if (n != null) s.updateSettings((x) => x.petName = n.trim());
              },
            ),
            _Switch(
              title: 'Sound effects',
              subtitle: 'Subtle sounds when you log and level up',
              value: st.sound,
              onChanged: (v) {
                s.updateSettings((x) => x.sound = v);
                if (v) Sfx.play('check');
              },
            ),
            _Switch(
              title: 'Remove level limits',
              subtitle: 'Every habit slot and colour, without levelling up',
              value: st.unlockAll,
              onChanged: (v) => s.updateSettings((x) => x.unlockAll = v),
            ),
          ]),
          const SectionLabel('Data'),
          _Group(children: [
            _Tile(
              title: 'Export backup',
              subtitle: 'Copies everything as JSON to the clipboard',
              trailing: const Icon(Icons.copy_rounded, size: 19, color: AppColors.muted),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: s.exportJson()));
                toast('Backup copied. Paste it somewhere safe.');
              },
            ),
            _Tile(
              title: 'Import backup',
              subtitle: 'Replaces current data',
              trailing: const Icon(Icons.download_rounded, size: 19, color: AppColors.muted),
              onTap: () async {
                final clip = await Clipboard.getData(Clipboard.kTextPlain);
                if (!context.mounted) return;
                final raw = await promptText(
                  context,
                  title: 'Paste backup JSON',
                  initial: clip?.text ?? '',
                  maxLines: 6,
                  action: 'Import',
                );
                if (raw == null || raw.trim().isEmpty) return;
                toast(s.importJson(raw) ? 'Backup restored' : "That doesn't look like a Hero Time backup");
              },
            ),
            _Tile(
              title: 'Reset everything',
              danger: true,
              onTap: () async {
                final ok = await confirm(
                  context,
                  title: 'Reset everything?',
                  body: 'All habits, logs and XP will be erased. Export a backup first if you might want it.',
                  action: 'Reset',
                );
                if (ok) s.resetAll();
              },
            ),
          ]),
          const SizedBox(height: 28),
          const Center(child: AppLogo(size: 40)),
          const SizedBox(height: 12),
          Center(child: Text('Hero Time', style: heading(14, color: AppColors.muted))),
          const SizedBox(height: 4),
          Center(child: Text('Everything stays on this device', style: ui(11.5, color: AppColors.faint))),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.border, indent: 16, endIndent: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.title, this.subtitle, this.trailing, this.onTap, this.enabled = true, this.danger = false});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled, danger;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.4,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: ui(15, weight: FontWeight.w600, color: danger ? AppColors.danger : AppColors.text)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: ui(12.5, color: AppColors.muted)),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({required this.title, required this.value, required this.onChanged, this.subtitle});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return _Tile(
      title: title,
      subtitle: subtitle,
      enabled: onChanged != null,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeTrackColor: AppColors.green,
      ),
    );
  }
}

/// Claude API key: entered here, stored encrypted on this phone. Claude writes Analysis, Actions and the reminders.
class _ApiKeyTile extends StatefulWidget {
  const _ApiKeyTile();

  @override
  State<_ApiKeyTile> createState() => _ApiKeyTileState();
}

class _ApiKeyTileState extends State<_ApiKeyTile> {
  String? _key;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    Coach.apiKey().then((k) => mounted ? setState(() => _key = k) : null);
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _edit() async {
    final c = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Claude API key', style: heading(19)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Paste a key from console.anthropic.com. It stays encrypted on this phone and is only sent to Anthropic.',
              style: ui(13, color: AppColors.muted, height: 1.4)),
          const SizedBox(height: 14),
          TextField(
            controller: c,
            autofocus: true,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            style: ui(15),
            decoration: fieldDeco(hint: 'sk-ant-...').copyWith(fillColor: AppColors.card),
          ),
        ]),
        actions: [
          if (_key != null)
            TextButton(onPressed: () => Navigator.pop(ctx, ''), child: Text('Remove', style: ui(14, color: AppColors.danger))),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: ui(14, color: AppColors.muted))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: Text('Save', style: ui(14, weight: FontWeight.w700, color: AppColors.green))),
        ],
      ),
    );
    if (res == null) return;
    if (res.trim().isEmpty) {
      await Coach.setKey(null);
      setState(() => _key = null);
      _toast('API key removed');
      return;
    }
    setState(() => _testing = true);
    final err = await Coach.test(res.trim());
    if (!mounted) return;
    setState(() => _testing = false);
    if (err != null) {
      _toast(err);
      return;
    }
    await Coach.setKey(res);
    Sfx.play('goal');
    setState(() => _key = res.trim());
    _toast('Connected. Claude is writing your Analysis, Actions and reminders.');
    Coach.refresh(StoreScope.of(context), force: true);
  }

  @override
  Widget build(BuildContext context) => _Tile(
        title: 'Claude API key',
        subtitle: _key == null ? 'Claude writes your Analysis, Actions and all three reminders' : 'Stored encrypted on this phone · Claude Sonnet 5.5',
        trailing: _testing
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.green))
            : Text(_key == null ? 'Add' : 'Connected',
                style: ui(14, weight: FontWeight.w700, color: _key == null ? AppColors.muted : AppColors.green)),
        onTap: _testing ? null : _edit,
      );
}

/// Rough Claude bill, from the token counts the API reports on every call.
class _UsageTile extends StatelessWidget {
  const _UsageTile();

  static String _usd(double v) => v < 0.01 && v > 0 ? '<\$0.01' : '\$${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Coach.usage,
        builder: (context, _, __) {
          final t = todayKey();
          final d = dayDate(t);
          final today = Coach.spend(from: t);
          final week = Coach.spend(from: t - 6);
          final month = Coach.spend(from: dayKey(DateTime(d.year, d.month, 1)));
          final all = Coach.spend();
          return _Tile(
            title: 'Claude bill (rough)',
            subtitle: 'Today ${_usd(today.usd)} · 7 days ${_usd(week.usd)} · ${monthShort[d.month - 1]} ${_usd(month.usd)}\n'
                '${all.calls} write-ups, ${(all.input / 1000).round()}k in / ${(all.output / 1000).round()}k out tokens since tracking began. '
                'At Sonnet 5.5 list prices; your Anthropic console has the exact bill.',
            trailing: Text(_usd(all.usd), style: ui(14, weight: FontWeight.w700)),
          );
        },
      );
}
