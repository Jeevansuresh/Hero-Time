// Run once after `flutter create`:  dart run tool/setup_android.dart
//
// Patches the generated Android project for scheduled notifications:
//  - enables core library desugaring (required by flutter_local_notifications)
//  - adds notification / boot / internet permissions and the plugin's receivers
//  - Health Connect (steps): minSdk 26, FlutterFragmentActivity, step permissions,
//    the permissions-rationale intent filter and the permission-usage alias
//  - sets the app label to "Hero Time"
//  - signs release builds with the key in android/key.properties when that file exists,
//    so every build is the same app to Android and updates keep your data
import 'dart:io';

const _desugarDep = 'com.android.tools:desugar_jdk_libs:2.1.4';

void main() {
  _patchGradle();
  _patchSigning();
  _patchManifest();
  _patchHealthConnect();
  _patchSyncLinks();
  stdout.writeln('\nDone. Now run:  flutter pub get && flutter run');
}

/// Release signing from android/key.properties (storeFile, storePassword, keyAlias, keyPassword).
/// Without that file, release builds keep using the debug key.
void _patchSigning() {
  final kts = File('android/app/build.gradle.kts');
  final groovy = File('android/app/build.gradle');
  if (kts.existsSync()) {
    var s = kts.readAsStringSync();
    if (s.contains('keystorePropertiesFile')) return;
    s = 'import java.io.FileInputStream\nimport java.util.Properties\n\n$s';
    s = s.replaceFirst('android {', '''val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }
''');
    const debug = 'signingConfig = signingConfigs.getByName("debug")';
    if (!s.contains(debug)) _fail('Could not find the release signingConfig line in ${kts.path}.');
    s = s.replaceFirst(debug,
        'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")');
    kts.writeAsStringSync(s);
    stdout.writeln('✓ ${kts.path}: release signing from key.properties');
  } else if (groovy.existsSync()) {
    var s = groovy.readAsStringSync();
    if (s.contains('keystorePropertiesFile')) return;
    s = s.replaceFirst('android {', '''def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        release {
            if (keystorePropertiesFile.exists()) {
                keyAlias keystoreProperties['keyAlias']
                keyPassword keystoreProperties['keyPassword']
                storeFile file(keystoreProperties['storeFile'])
                storePassword keystoreProperties['storePassword']
            }
        }
    }
''');
    const debug = 'signingConfig signingConfigs.debug';
    if (!s.contains(debug)) _fail('Could not find the release signingConfig line in ${groovy.path}.');
    s = s.replaceFirst(debug,
        'signingConfig keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug');
    groovy.writeAsStringSync(s);
    stdout.writeln('✓ ${groovy.path}: release signing from key.properties');
  }
}

void _patchGradle() {
  final kts = File('android/app/build.gradle.kts');
  final groovy = File('android/app/build.gradle');

  if (kts.existsSync()) {
    var s = kts.readAsStringSync();
    if (!s.contains('isCoreLibraryDesugaringEnabled')) {
      if (!s.contains('compileOptions {')) {
        _fail('Could not find "compileOptions {" in ${kts.path}. Add isCoreLibraryDesugaringEnabled = true manually.');
      }
      s = s.replaceFirst('compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true');
    }
    if (!s.contains('desugar_jdk_libs')) {
      s += '\ndependencies {\n    coreLibraryDesugaring("$_desugarDep")\n}\n';
    }
    kts.writeAsStringSync(s);
    stdout.writeln('✓ ${kts.path}: desugaring enabled');
  } else if (groovy.existsSync()) {
    var s = groovy.readAsStringSync();
    if (!s.contains('coreLibraryDesugaringEnabled')) {
      if (!s.contains('compileOptions {')) {
        _fail('Could not find "compileOptions {" in ${groovy.path}. Add coreLibraryDesugaringEnabled true manually.');
      }
      s = s.replaceFirst('compileOptions {', 'compileOptions {\n        coreLibraryDesugaringEnabled true');
    }
    if (!s.contains('desugar_jdk_libs')) {
      s += "\ndependencies {\n    coreLibraryDesugaring '$_desugarDep'\n}\n";
    }
    groovy.writeAsStringSync(s);
    stdout.writeln('✓ ${groovy.path}: desugaring enabled');
  } else {
    _fail('No android/app/build.gradle(.kts). Run `flutter create --platforms=android .` first.');
  }
}

void _patchManifest() {
  final f = File('android/app/src/main/AndroidManifest.xml');
  if (!f.existsSync()) _fail('Missing ${f.path}. Run `flutter create --platforms=android .` first.');
  var s = f.readAsStringSync();

  const perms = [
    'android.permission.INTERNET',
    'android.permission.POST_NOTIFICATIONS',
    'android.permission.RECEIVE_BOOT_COMPLETED',
    'android.permission.VIBRATE',
    'android.permission.USE_EXACT_ALARM', // reminders fire on time (auto-granted, Android 13+)
  ];
  final missing = perms.where((p) => !s.contains('"$p"')).map((p) => '    <uses-permission android:name="$p"/>\n').join();
  if (missing.isNotEmpty) {
    final i = s.indexOf('<application');
    s = s.substring(0, i) + missing + '\n    ' + s.substring(i);
  }
  if (!s.contains('SCHEDULE_EXACT_ALARM')) {
    // Android 12 has no USE_EXACT_ALARM; it uses this user-grantable one instead.
    final i = s.indexOf('<application');
    s = s.substring(0, i) +
        '<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" android:maxSdkVersion="32"/>\n\n    ' +
        s.substring(i);
  }

  if (!s.contains('ScheduledNotificationReceiver')) {
    const receivers = '''
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
''';
    final i = s.lastIndexOf('</application>');
    s = s.substring(0, i) + receivers + '    ' + s.substring(i);
  }

  s = s.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="Hero Time"');
  f.writeAsStringSync(s);
  stdout.writeln('✓ ${f.path}: permissions, receivers, label');
}

/// Health Connect needs Android 8 (API 26)+, a FragmentActivity for its permission
/// screen, and a few manifest entries (see the `health` package README).
void _patchHealthConnect() {
  // minSdk 26
  for (final f in [File('android/app/build.gradle.kts'), File('android/app/build.gradle')]) {
    if (!f.existsSync()) continue;
    var s = f.readAsStringSync();
    s = s.replaceAll(RegExp(r'minSdk\s*=\s*flutter\.minSdkVersion'), 'minSdk = 26');
    s = s.replaceAll(RegExp(r'minSdkVersion\s+flutter\.minSdkVersion'), 'minSdkVersion 26');
    f.writeAsStringSync(s);
    stdout.writeln('✓ ${f.path}: minSdk 26');
  }

  // MainActivity extends FlutterFragmentActivity
  final kt = Directory('android/app/src/main/kotlin')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('MainActivity.kt'))
      .firstOrNull;
  if (kt == null) _fail('Could not find MainActivity.kt.');
  var k = kt.readAsStringSync();
  k = k
      .replaceAll('io.flutter.embedding.android.FlutterActivity', 'io.flutter.embedding.android.FlutterFragmentActivity')
      .replaceAll(RegExp(r':\s*FlutterActivity\(\)'), ': FlutterFragmentActivity()');
  kt.writeAsStringSync(k);
  stdout.writeln('✓ ${kt.path}: FlutterFragmentActivity');

  final f = File('android/app/src/main/AndroidManifest.xml');
  var s = f.readAsStringSync();
  const perms = [
    'android.permission.health.READ_STEPS',
    'android.permission.health.READ_HEALTH_DATA_IN_BACKGROUND',
    'android.permission.ACTIVITY_RECOGNITION',
  ];
  final missing = perms.where((p) => !s.contains('"$p"')).map((p) => '    <uses-permission android:name="$p"/>\n').join();
  if (missing.isNotEmpty) {
    final i = s.indexOf('<application');
    s = s.substring(0, i) + missing + '\n    ' + s.substring(i);
  }
  if (!s.contains('com.google.android.apps.healthdata')) {
    const q = '''
    <queries>
        <package android:name="com.google.android.apps.healthdata" />
        <intent>
            <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE" />
        </intent>
    </queries>
''';
    if (s.contains('<queries>')) {
      s = s.replaceFirst('<queries>', q.trim().replaceFirst('</queries>', '').trimRight());
    } else {
      final i = s.indexOf('<application');
      s = s.substring(0, i) + q.trimLeft() + '\n    ' + s.substring(i);
    }
  }
  if (!s.contains('ACTION_SHOW_PERMISSIONS_RATIONALE" />\n            </intent-filter>')) {
    // Intent filter on MainActivity: Health Connect opens it to explain why we ask.
    final a = s.indexOf('android:name=".MainActivity"');
    if (a < 0) _fail('Could not find .MainActivity in the manifest.');
    final end = s.indexOf('</activity>', a);
    s = s.substring(0, end) +
        '''    <intent-filter>
                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE" />
            </intent-filter>
        ''' +
        s.substring(end);
  }
  if (!s.contains('ViewPermissionUsageActivity')) {
    const alias = '''
        <activity-alias
            android:name="ViewPermissionUsageActivity"
            android:exported="true"
            android:targetActivity=".MainActivity"
            android:permission="android.permission.START_VIEW_PERMISSION_USAGE">
            <intent-filter>
                <action android:name="android.intent.action.VIEW_PERMISSION_USAGE" />
                <category android:name="android.intent.category.HEALTH_PERMISSIONS" />
            </intent-filter>
        </activity-alias>
''';
    final i = s.lastIndexOf('</application>');
    s = s.substring(0, i) + alias + '    ' + s.substring(i);
  }
  f.writeAsStringSync(s);
  stdout.writeln('✓ ${f.path}: Health Connect permissions, queries, rationale and usage alias');
}

/// "Sync to Hero Time" links from ChatGPT: the web page at
/// jeevansuresh.github.io/Hero-Time/sync/ hands off to herotime://sync?…, which
/// opens the app. Flutter's own deep-link routing is turned off so app_links
/// gets the link instead of the Navigator.
void _patchSyncLinks() {
  final f = File('android/app/src/main/AndroidManifest.xml');
  var s = f.readAsStringSync();
  if (!s.contains('android:scheme="herotime"')) {
    final a = s.indexOf('android:name=".MainActivity"');
    if (a < 0) _fail('Could not find .MainActivity in the manifest.');
    final end = s.indexOf('</activity>', a);
    s = s.substring(0, end) +
        '''    <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="herotime" android:host="sync" />
            </intent-filter>
            <meta-data android:name="flutter_deeplinking_enabled" android:value="false" />
        ''' +
        s.substring(end);
  }
  f.writeAsStringSync(s);
  stdout.writeln('✓ ${f.path}: herotime://sync links');
}

Never _fail(String msg) {
  stderr.writeln('✗ $msg');
  exit(1);
}
