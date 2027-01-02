import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:todo/models/category.dart';
import 'package:todo/models/repeat_schedule.dart';
import 'package:todo/models/routine.dart';
import 'package:todo/providers/category_provider.dart';
import 'package:todo/providers/routine_provider.dart';
import 'package:todo/widgets/routine_list.dart';

/// Keeps routines in memory instead of hitting Localstore.
class _FakeRoutineProvider extends RoutineProvider {
  _FakeRoutineProvider(List<Routine> routines) : super(tableName: "routines") {
    for (final r in routines) {
      itemsMap[r.id!] = r;
    }
  }

  @override
  Future addOrUpdate(Routine item, {bool notify = true}) async {
    itemsMap[item.id!] = item;
    if (notify) notifyListeners();
  }
}

Routine routine(String id, int order, String categoryId) => Routine(
  id: id,
  title: id,
  categoryId: categoryId,
  order: order,
  schedule: RepeatSchedule(),
);

const home = Category(
  id: 'home',
  name: 'Home',
  iconName: 'home',
  color: Colors.red,
  order: 1,
);
const health = Category(
  id: 'health',
  name: 'Health',
  iconName: 'leaf',
  color: Colors.green,
  order: 0,
);

void main() {
  Future<_FakeRoutineProvider> pump(WidgetTester tester) async {
    final provider = _FakeRoutineProvider([
      routine('Vacuum', 0, 'home'),
      routine('Stretch', 1, 'health'),
      routine('Dust', 2, 'home'),
      routine('Walk', 3, 'health'),
    ]);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RoutineProvider>.value(value: provider),
          ChangeNotifierProvider(
            create:
                (_) =>
                    CategoryProvider(tableName: "categories")
                      ..itemsMap['home'] = home
                      ..itemsMap['health'] = health,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: CustomScrollView(slivers: [RoutineList()])),
        ),
      ),
    );
    return provider;
  }

  double top(WidgetTester tester, String title) =>
      tester.getTopLeft(find.text(title)).dy;

  Finder inTile(String title, Finder matching) => find.descendant(
    of: find.widgetWithText(ListTile, title),
    matching: matching,
  );

  testWidgets('groups by category, in category then routine order', (
    tester,
  ) async {
    await pump(tester);

    final tops = [
      for (final title in ['Stretch', 'Walk', 'Vacuum', 'Dust'])
        top(tester, title),
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('shows the category icon with the position in the category', (
    tester,
  ) async {
    await pump(tester);

    final icon = tester.widget<Icon>(inTile('Dust', find.byType(Icon)));
    expect(icon.icon, home.icon);
    expect(icon.color, home.color);
    expect(inTile('Dust', find.text('2')), findsOneWidget);
    expect(inTile('Walk', find.text('2')), findsOneWidget);
  });

  testWidgets('dragging reprioritises within the category only', (
    tester,
  ) async {
    final provider = await pump(tester);

    final distance = top(tester, 'Vacuum') - top(tester, 'Dust') - 10;
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Dust')),
    );
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, distance / 10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(provider.getItemById('Dust').order, 0);
    expect(provider.getItemById('Vacuum').order, 1);
    expect(provider.getItemById('Stretch').order, 1);
    expect(provider.getItemById('Walk').order, 3);
    expect(top(tester, 'Dust'), lessThan(top(tester, 'Vacuum')));
  });
}
