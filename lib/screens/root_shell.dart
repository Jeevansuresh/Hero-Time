import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../awareness.dart';
import '../coach.dart';
import '../store.dart';
import '../theme.dart';
import 'actions_screen.dart';
import 'analysis_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

/// Today · Analysis · Actions · Settings, with a bottom bar on the paper.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  static void goTo(BuildContext context, int tab) => context.findAncestorStateOfType<_RootShellState>()?._go(tab);

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tab = 0;

  void _go(int i) {
    if (i == _tab) return;
    HapticFeedback.selectionClick();
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final alert = Coach.brief.value?.analysis.any((f) => f.bad) ?? (s.habits.isNotEmpty && Awareness(s).fix.any((r) => r.severity >= 3));
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      child: Stack(
        children: [
          IndexedStack(
            index: _tab,
            children: const [HomeScreen(), AnalysisScreen(), ActionsScreen(), SettingsScreen(inTab: true)],
          ),
          Positioned(left: 0, right: 0, bottom: 0, child: _TabBar(index: _tab, alert: alert, onTap: _go)),
        ],
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.index, required this.alert, required this.onTap});
  final int index;
  final bool alert;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Today'),
    (Icons.insights_outlined, Icons.insights_rounded, 'Analysis'),
    (Icons.checklist_rounded, Icons.checklist_rounded, 'Actions'),
    (Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Material(
      color: AppColors.bg,
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, 6, 8, 8 + MediaQuery.of(context).padding.bottom),
        child: Row(
          children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == index,
                  label: _items[i].$3,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: ExcludeSemantics(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: reduce ? Duration.zero : const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                              decoration: BoxDecoration(
                                color: i == index ? AppColors.claySoft : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(i == index ? _items[i].$2 : _items[i].$1,
                                      size: 22, color: i == index ? AppColors.clay : AppColors.muted),
                                  if (i == 1 && alert)
                                    Positioned(
                                      right: -3,
                                      top: -1,
                                      child: Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: AppColors.clay,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: AppColors.bg, width: 1.5),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(_items[i].$3,
                                style: ui(11,
                                    weight: i == index ? FontWeight.w600 : FontWeight.w500,
                                    color: i == index ? AppColors.clay : AppColors.muted)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
