import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'music.dart';
import 'coach.dart';
import 'notifications.dart';
import 'sfx.dart';
import 'widgets/character.dart';
import 'screens/character_screen.dart';
import 'screens/root_shell.dart';
import 'store.dart';
import 'theme.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();
final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.bg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  await Reminders.init();
  await Coach.init();
  Sfx.warmUp();
  final store = AppStore();
  await store.load();
  store.onLevelUp = (from, to) {
    final fresh = store.settings.unlockAll ? <Alien>[] : aliens.where((a) => a.level > from && a.level <= to).toList();
    Future.delayed(const Duration(milliseconds: 350), () {
      Sfx.play(fresh.isEmpty ? 'levelup' : 'unlock');
      messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          persist: false, // snackbars with an action otherwise stay until tapped
          duration: const Duration(seconds: 4),
          content: Text(fresh.isEmpty ? "Omnitrix upgraded! You're Lv $to" : 'New DNA unlocked: ${fresh.last.name}'),
          action: fresh.isEmpty
              ? null
              : SnackBarAction(
                  label: 'Meet',
                  onPressed: () => navigatorKey.currentState?.pushNamed('/companion'),
                ),
        ));
    });
  };

  store.addListener(() => Music.sync(store));
  Music.sync(store);

  runApp(StoreScope(store: store, child: const HeroTimeApp()));

  Reminders.reschedule(store);
  Coach.refresh(store);
  if (store.settings.reminderOn) Reminders.requestPermission();
}

class HeroTimeApp extends StatefulWidget {
  const HeroTimeApp({super.key});

  @override
  State<HeroTimeApp> createState() => _HeroTimeAppState();
}

class _HeroTimeAppState extends State<HeroTimeApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back after midnight should roll "today" over and re-plan reminders.
    if (state == AppLifecycleState.resumed) StoreScope.read(context).refresh();
    // Lobby music only plays while the app is on screen.
    Music.setForeground(state == AppLifecycleState.resumed);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hero Time',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      navigatorKey: navigatorKey,
      routes: {'/companion': (_) => const CharacterScreen()},
      theme: buildTheme(),
      home: const RootShell(),
    );
  }
}
