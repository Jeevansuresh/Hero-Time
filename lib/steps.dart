import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'models.dart';
import 'store.dart';

/// Daily steps from Android Health Connect. Your phone's health app (OnePlus
/// OHealth, Google Fit, Samsung Health…) writes steps to Health Connect; Hero Time
/// reads the daily totals. Synced when the app opens, and every night at 11:59 PM
/// in the background.
class StepSync {
  static final _health = Health();
  static bool _configured = false;
  static const _types = [HealthDataType.STEPS];
  static const _task = 'hero-time-steps-nightly';

  /// Last problem, shown on the Steps screen (null when fine).
  static final error = ValueNotifier<String?>(null);
  static final busy = ValueNotifier<bool>(false);

  static bool get supported => !kIsWeb && Platform.isAndroid;

  static Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  /// Health Connect status: true available, false needs install/update.
  static Future<bool> available() async {
    if (!supported) return false;
    await _configure();
    return await _health.getHealthConnectSdkStatus() == HealthConnectSdkStatus.sdkAvailable;
  }

  static Future<void> installHealthConnect() async {
    await _configure();
    await _health.installHealthConnect();
  }

  /// Asks for step access (and background access, for the nightly sync).
  /// Returns null on success, or what went wrong.
  static Future<String?> connect(AppStore s) async {
    if (!supported) return 'Steps sync works on Android phones only.';
    try {
      if (!await available()) {
        await installHealthConnect();
        return 'Install or update Health Connect from the Play Store, then tap Connect again.';
      }
      final ok = await _health.requestAuthorization(_types, permissions: const [HealthDataAccess.READ]);
      if (!ok) return 'Hero Time needs permission to read steps. Allow it in Health Connect.';
      if (await _health.isHealthDataInBackgroundAvailable() && !await _health.isHealthDataInBackgroundAuthorized()) {
        await _health.requestHealthDataInBackgroundAuthorization();
      }
      s.updateSettings((x) => x.stepsLinked = true);
      await scheduleNightly();
      return await sync(s);
    } catch (e) {
      debugPrint('StepSync.connect: $e');
      return 'Could not connect to Health Connect.';
    }
  }

  /// Reads the daily totals for the last [days] days (today included).
  static Future<Map<int, int>> _read(int days) async {
    await _configure();
    final now = DateTime.now();
    final out = <int, int>{};
    for (var i = days - 1; i >= 0; i--) {
      final start = DateTime(now.year, now.month, now.day - i);
      final end = i == 0 ? now : DateTime(now.year, now.month, now.day - i + 1);
      final n = await _health.getTotalStepsInInterval(start, end);
      if (n != null) out[dayKey(start)] = n;
    }
    return out;
  }

  /// Foreground sync: fills in the days since the last sync (up to 30).
  /// Returns null on success, or what went wrong.
  /// [days] re-reads that many days regardless of the last sync (max 30).
  static Future<String?> sync(AppStore s, {int? days}) async {
    if (!supported || !s.settings.stepsLinked || busy.value) return null;
    busy.value = true;
    try {
      final last = s.stepsSyncedAt;
      final gap = days?.clamp(1, 30) ?? (last == null ? 30 : (todayKey() - dayKey(last) + 2).clamp(2, 30));
      final has = await _health.hasPermissions(_types, permissions: const [HealthDataAccess.READ]);
      if (has == false) {
        error.value = 'Step access was turned off. Tap Connect to allow it again.';
        return error.value;
      }
      s.mergeSteps(await _read(gap));
      error.value = null;
      return null;
    } catch (e) {
      debugPrint('StepSync.sync: $e');
      error.value = 'Could not read steps from Health Connect.';
      return error.value;
    } finally {
      busy.value = false;
    }
  }

  // ---------------- nightly background sync ----------------

  static Future<void> init() async {
    if (!supported) return;
    try {
      await Workmanager().initialize(stepsCallbackDispatcher);
    } catch (e) {
      debugPrint('StepSync.init: $e');
    }
  }

  /// Queues the next run for 11:59 PM (replacing any queued one).
  static Future<void> scheduleNightly() async {
    if (!supported) return;
    final now = DateTime.now();
    var at = DateTime(now.year, now.month, now.day, 23, 59);
    if (!at.isAfter(now.add(const Duration(minutes: 1)))) at = at.add(const Duration(days: 1));
    try {
      await Workmanager().registerOneOffTask(
        _task,
        _task,
        initialDelay: at.difference(now),
        existingWorkPolicy: ExistingWorkPolicy.replace,
      );
    } catch (e) {
      debugPrint('StepSync.scheduleNightly: $e');
    }
  }

  /// Runs in the background isolate: reads the last 2 days and writes them
  /// straight into storage; the app picks them up next time it opens.
  static Future<void> backgroundSync() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    final fresh = await _read(2);
    final raw = p.getString(AppStore.kSteps);
    final m = <int, int>{};
    if (raw != null) {
      final j = AppStore.decodeSteps(raw);
      m.addAll(j);
    }
    m.addAll(fresh);
    await p.setString(AppStore.kSteps, AppStore.encodeSteps(m));
    await p.setInt(AppStore.kStepsSyncedAt, DateTime.now().millisecondsSinceEpoch);
  }
}

@pragma('vm:entry-point')
void stepsCallbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      await StepSync.backgroundSync();
    } catch (e) {
      debugPrint('Nightly steps sync failed: $e');
    } finally {
      await StepSync.scheduleNightly();
    }
    return true;
  });
}
