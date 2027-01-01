import 'package:flutter/services.dart';

/// An app whose daily usage we show. Some apps ship under more than one
/// Android package name depending on region.
class TrackedApp {
  final String name;
  final List<String> packages;

  const TrackedApp(this.name, this.packages);
}

/// Hardcoded for the proof of concept.
const List<TrackedApp> kTrackedApps = [
  TrackedApp('TikTok', [
    'com.zhiliaoapp.musically',
    'com.ss.android.ugc.trill',
  ]),
  TrackedApp('Duolingo', ['com.duolingo']),
  TrackedApp('AnkiDroid', ['com.ichi2.anki']),
];

class AppUsageStatus {
  final bool usageAccess;
  final bool accessibility;

  const AppUsageStatus({
    required this.usageAccess,
    required this.accessibility,
  });
}

/// Talks to the Android side, see MainActivity.kt.
class AppUsageService {
  static const MethodChannel channel = MethodChannel('todo/app_usage');

  Future<AppUsageStatus> getStatus() async {
    final status = await channel.invokeMapMethod<String, bool>('getStatus');
    return AppUsageStatus(
      usageAccess: status?['usageAccess'] ?? false,
      accessibility: status?['accessibility'] ?? false,
    );
  }

  /// Time spent in each of [kTrackedApps] since midnight.
  Future<Map<TrackedApp, Duration>> getTodayUsage() async {
    final millis = await channel.invokeMapMethod<String, int>('getTodayUsage', {
      'packages': [for (final app in kTrackedApps) ...app.packages],
    });
    return {
      for (final app in kTrackedApps)
        app: Duration(
          milliseconds: app.packages.fold(
            0,
            (total, package) => total + (millis?[package] ?? 0),
          ),
        ),
    };
  }

  Future<void> openUsageAccessSettings() =>
      channel.invokeMethod('openUsageAccessSettings');

  Future<void> openAccessibilitySettings() =>
      channel.invokeMethod('openAccessibilitySettings');
}
