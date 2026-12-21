import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'coach.dart';
import 'notifications.dart';
import 'nutrition.dart';
import 'screens/food_screen.dart';
import 'sfx.dart';
import 'screens/root_shell.dart';
import 'stats.dart';
import 'steps.dart';
import 'store.dart';
import 'theme.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();
final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.bg,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  await Reminders.init();
  await Coach.init();
  Sfx.warmUp();
  final store = AppStore();
  await store.load();
  store.onLevelUp = (from, to) {
    final slot = !store.settings.unlockAll && slotLevels.any((l) => l > from && l <= to);
    Future.delayed(const Duration(milliseconds: 350), () {
      Sfx.play('levelup');
      messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(slot ? 'Level $to reached. A new habit slot is open.' : 'Level $to reached. Keep it going.'),
        ));
    });
  };

  runApp(StoreScope(store: store, child: const HeroTimeApp()));

  Reminders.reschedule(store);
  Coach.refresh(store);
  if (store.settings.reminderOn) Reminders.requestPermission();
  await StepSync.init();
  if (store.settings.stepsLinked) {
    StepSync.scheduleNightly();
    StepSync.sync(store);
  }
}

class HeroTimeApp extends StatefulWidget {
  const HeroTimeApp({super.key});

  @override
  State<HeroTimeApp> createState() => _HeroTimeAppState();
}

class _HeroTimeAppState extends State<HeroTimeApp> with WidgetsBindingObserver {
  StreamSubscription<Uri>? _links;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // "Sync to Hero Time" links from ChatGPT arrive as herotime://sync?d=…&m=…
    // (the first one too: uriLinkStream replays the link the app was opened with).
    try {
      _links = AppLinks().uriLinkStream.listen(_openLink, onError: (_) {});
    } catch (_) {}
  }

  void _openLink(Uri uri) {
    final m = parseMeals(uri.toString());
    if (m == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = navigatorKey.currentContext;
      if (ctx != null) showImportSheet(ctx, m);
    });
  }

  @override
  void dispose() {
    _links?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back after midnight should roll "today" over and re-plan reminders.
    if (state == AppLifecycleState.resumed) {
      final s = StoreScope.read(context);
      s.refresh();
      if (s.settings.stepsLinked) s.reloadSteps().then((_) => StepSync.sync(s));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hero Time',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      home: const RootShell(),
    );
  }
}
