import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:todo/celebration/circuit_animation.dart';
import 'package:todo/date.dart';
import 'package:todo/models/category.dart';
import 'package:todo/models/repeat_schedule.dart';
import 'package:todo/models/routine.dart';
import 'package:todo/providers/category_provider.dart';
import 'package:todo/providers/routine_provider.dart';
import 'package:todo/widgets/routine_tiles.dart';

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

class _FakeCategoryProvider extends CategoryProvider {
  _FakeCategoryProvider(List<Category> categories)
    : super(tableName: "categories") {
    for (final c in categories) {
      itemsMap[c.id!] = c;
    }
  }
}

/// Never completed, so due now.
Routine due(String id, int order, {String? categoryId}) => Routine(
  id: id,
  title: id,
  categoryId: categoryId,
  order: order,
  schedule: RepeatSchedule(),
  lastCompletedDate: Date.fromMillisecondsSinceEpoch(0),
);

/// Completed just now, so not due.
Routine notDue(String id, int order, {String? categoryId}) =>
    due(id, order, categoryId: categoryId).done();

const home = Category(id: 'home', name: 'Home', order: 1);
const health = Category(id: 'health', name: 'Health', order: 0);

void main() {
  Future<_FakeRoutineProvider> pump(
    WidgetTester tester,
    List<Routine> routines, {
    Widget screen = const Scaffold(body: RoutineTiles()),
  }) async {
    final provider = _FakeRoutineProvider(routines);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RoutineProvider>.value(value: provider),
          ChangeNotifierProvider<CategoryProvider>(
            create: (_) => _FakeCategoryProvider([home, health]),
          ),
        ],
        child: MaterialApp(home: screen),
      ),
    );
    return provider;
  }

  /// Swipes the tile right, completing the shown routine.
  Future<void> swipeDone(WidgetTester tester) async {
    await tester.drag(find.byType(ListTile), const Offset(600, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
  }

  SegmentedBar bar(WidgetTester tester) =>
      tester.widget<SegmentedBar>(find.byType(SegmentedBar));

  testWidgets('shows a tile per category with routines due, in order', (
    tester,
  ) async {
    await pump(tester, [
      due('Loose', 0),
      due('Orphan', 1, categoryId: 'deleted'),
      due('Vacuum', 2, categoryId: 'home'),
      due('Stretch', 3, categoryId: 'health'),
    ]);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(find.byType(RoutineCategoryTile), findsNWidgets(3));
    expect(top('Stretch'), lessThan(top('Vacuum')));
    expect(top('Vacuum'), lessThan(top('Loose')));
  });

  testWidgets('omits categories with nothing due', (tester) async {
    await pump(tester, [
      notDue('A', 0, categoryId: 'home'),
      due('B', 1, categoryId: 'health'),
    ]);

    expect(find.byType(RoutineCategoryTile), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('A'), findsNothing);
  });

  testWidgets('focuses the first due routine', (tester) async {
    await pump(tester, [due('A', 0), due('B', 1), due('C', 2), notDue('D', 3)]);

    expect(find.text('A'), findsOneWidget);
    expect(bar(tester).total, 4);
    expect(bar(tester).done, 1);
  });

  testWidgets('swap cycles the focus through due routines and wraps', (
    tester,
  ) async {
    await pump(tester, [due('A', 0), due('B', 1), notDue('C', 2)]);

    await tester.tap(find.byIcon(Icons.swap_horiz));
    await tester.pump();
    expect(find.text('B'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.swap_horiz));
    await tester.pump();
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('a completed routine moves the focus on', (tester) async {
    final provider = await pump(tester, [due('A', 0), due('B', 1)]);

    await swipeDone(tester);

    expect(provider.getItemById('A').isDue, isFalse);
    expect(find.text('B'), findsOneWidget);
    expect(bar(tester).total, 2);
    expect(bar(tester).done, 1);
  });

  testWidgets('swiping anywhere on the tile slides away only the title', (
    tester,
  ) async {
    final provider = await pump(tester, [
      due('A', 0),
      due('B', 1),
      due('C', 2),
    ]);
    final tile = tester.getRect(find.byType(ListTile));
    final parts = [
      find.byType(Icon).first,
      find.byType(SegmentedBar),
      find.byIcon(Icons.swap_horiz),
    ];
    final before = [for (final part in parts) tester.getTopLeft(part)];
    final titleBefore = tester.getTopLeft(find.text('A'));

    // Drag from the icon: only the title follows.
    final gesture = await tester.startGesture(tester.getCenter(parts.first));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(360, 0));
    await tester.pump();
    expect(tester.getTopLeft(find.text('A')).dx, greaterThan(titleBefore.dx));
    expect(tester.getRect(find.byType(ListTile)), tile);
    expect([for (final part in parts) tester.getTopLeft(part)], before);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(provider.getItemById('A').isDue, isFalse);
    expect(tester.getTopLeft(find.text('B')), titleBefore);

    // From the bottom edge, under the progress bar.
    await tester.dragFrom(
      tile.bottomCenter - const Offset(0, 2),
      const Offset(600, 0),
    );
    await tester.pumpAndSettle();
    expect(provider.getItemById('B').isDue, isFalse);
    expect(find.text('C'), findsOneWidget);
  });

  testWidgets('a short swipe leaves the routine due', (tester) async {
    final provider = await pump(tester, [due('A', 0), due('B', 1)]);
    final titleBefore = tester.getTopLeft(find.text('A'));

    await tester.drag(find.byType(ListTile), const Offset(100, 0));
    await tester.pumpAndSettle();

    expect(provider.getItemById('A').isDue, isTrue);
    expect(tester.getTopLeft(find.text('A')), titleBefore);
  });

  testWidgets('saves a swiped routine if removed mid slide', (tester) async {
    final provider = await pump(tester, [due('A', 0), due('B', 1)]);

    await tester.drag(find.byType(ListTile), const Offset(600, 0));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(provider.getItemById('A').isDue, isFalse);
  });

  testWidgets('swipes away and runs the lines once nothing is due', (
    tester,
  ) async {
    final provider = await pump(tester, [due('A', 0)]);

    await swipeDone(tester);
    expect(find.byType(CircuitAnimation), findsOneWidget);

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(provider.getItemById('A').isDue, isFalse);
    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(CircuitAnimation), findsNothing);
  });

  testWidgets('shows no progress bar for a lone routine', (tester) async {
    await pump(tester, [due('A', 0)]);

    expect(find.byType(SegmentedBar), findsNothing);
  });

  testWidgets('tiles are as tall as task tiles, with the icon centred', (
    tester,
  ) async {
    await pump(tester, [
      due('A', 0, categoryId: 'home'),
      due('B', 1, categoryId: 'health'),
      due('C', 2, categoryId: 'health'),
    ]);

    // A task tile is a one line ListTile.
    for (final tile in find.byType(ListTile).evaluate()) {
      final finder = find.byWidget(tile.widget);
      expect(tester.getSize(finder).height, 56);
      final icon = find.descendant(of: finder, matching: find.byType(Icon));
      expect(tester.getCenter(icon.first).dy, tester.getCenter(finder).dy);
    }
  });

  testWidgets('the lines end at the bottom of the list, above the tab bar', (
    tester,
  ) async {
    await pump(
      tester,
      [due('A', 0)],
      screen: const Scaffold(
        body: CustomScrollView(
          slivers: [SliverToBoxAdapter(child: RoutineTiles())],
        ),
        bottomNavigationBar: SizedBox(key: Key('tabs'), height: 56),
      ),
    );

    await swipeDone(tester);

    final lines = tester.widget<CircuitAnimation>(
      find.byType(CircuitAnimation),
    );
    expect(
      lines.resolveTarget()!.top,
      tester.getTopLeft(find.byKey(const Key('tabs'))).dy -
          lines.options.thickness / 2,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('the lines match the category colour', (tester) async {
    await pump(tester, [due('A', 0, categoryId: 'home')]);

    await swipeDone(tester);

    final lines = tester.widget<CircuitAnimation>(
      find.byType(CircuitAnimation),
    );
    expect(lines.request.colour, home.color);
    await tester.pumpAndSettle();
  });

  testWidgets('is empty when no routines are due', (tester) async {
    await pump(tester, [notDue('A', 0)]);

    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('does not run the lines while routines are still due', (
    tester,
  ) async {
    await pump(tester, [due('a', 0), due('b', 1)]);
    await swipeDone(tester);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.byType(CircuitAnimation), findsNothing);
  });
}
