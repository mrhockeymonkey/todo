import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo/tools/app_usage/app_usage_screen.dart';
import 'package:todo/tools/app_usage/app_usage_service.dart';

void main() {
  void mockAndroid(
    WidgetTester tester, {
    required bool usageAccess,
    Map<String, int> millis = const {},
  }) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      AppUsageService.channel,
      (call) async => switch (call.method) {
        'getStatus' => {
          'usageAccess': usageAccess,
          'accessibility': usageAccess,
        },
        'getTodayUsage' => millis,
        _ => null,
      },
    );
  }

  testWidgets('asks for permissions when they are missing', (tester) async {
    mockAndroid(tester, usageAccess: false);

    await tester.pumpWidget(const MaterialApp(home: AppUsageScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Enable'), findsNWidgets(2));
    expect(find.text('–'), findsNWidgets(3));
  });

  testWidgets('shows today\'s time, adding up regional packages', (
    tester,
  ) async {
    mockAndroid(
      tester,
      usageAccess: true,
      millis: {
        'com.zhiliaoapp.musically': const Duration(minutes: 60).inMilliseconds,
        'com.ss.android.ugc.trill': const Duration(minutes: 5).inMilliseconds,
        'com.duolingo': const Duration(minutes: 12).inMilliseconds,
      },
    );

    await tester.pumpWidget(const MaterialApp(home: AppUsageScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Enable'), findsNothing);
    expect(find.text('1h 5m'), findsOneWidget);
    expect(find.text('12m'), findsOneWidget);
    expect(find.text('0s'), findsOneWidget);
  });
}
