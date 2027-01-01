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
    List<Routine> routines,
  ) async {
    final provider = _FakeRoutineProvider(routines);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RoutineProvider>.value(value: provider),
          ChangeNotifierProvider<CategoryProvider>(
            create: (_) => _FakeCategoryProvider([home, health]),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: RoutineTiles())),
      ),
    );
    return provider;
  }

  /// Swipes the shown routine's title right, completing it.
  Future<void> swipeDone(WidgetTester tester) async {
    await tester.drag(find.byType(Dismissible), const Offset(600, 0));
    // The title settles back before the routine is marked done.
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
    expect(find.text('Default'), findsOneWidget);
  });

  testWidgets('omits categories with nothing due', (tester) async {
    await pump(tester, [
      notDue('A', 0, categoryId: 'home'),
      due('B', 1, categoryId: 'health'),
    ]);

    expect(find.byType(RoutineCategoryTile), findsOneWidget);
    expect(find.text('Health'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets('focuses the first due routine', (tester) async {
    await pump(tester, [due('A', 0), due('B', 1), due('C', 2), notDue('D', 3)]);

    expect(find.text('A'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);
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

  testWidgets('swiping marks the focused routine done but keeps the tile', (
    tester,
  ) async {
    final provider = await pump(tester, [due('A', 0), due('B', 1)]);

    Offset at(Finder f) => tester.getTopLeft(f);
    final bar = find.byType(SegmentedBar);
    final subtitle = find.text('Default');
    final swap = find.byIcon(Icons.swap_horiz);
    final barBefore = at(bar);
    final subtitleBefore = at(subtitle);
    final swapBefore = at(swap);
    final titleBefore = at(find.text('A'));

    // Mid-swipe only the title has moved.
    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(at(find.text('A')).dx, greaterThan(titleBefore.dx));
    expect(at(bar), barBefore);
    expect(at(subtitle), subtitleBefore);
    expect(at(swap), swapBefore);

    await gesture.moveBy(const Offset(500, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(provider.getItemById('A').isDue, isFalse);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('swipes away then runs the lines once nothing is due', (
    tester,
  ) async {
    final provider = await pump(tester, [due('A', 0)]);

    await swipeDone(tester);
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.byType(CircuitAnimation), findsNothing);

    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(provider.getItemById('A').isDue, isFalse);
    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(CircuitAnimation), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(CircuitAnimation), findsNothing);
  });

  testWidgets('saves the last routine if removed while swiping away', (
    tester,
  ) async {
    final provider = await pump(tester, [due('A', 0)]);

    await swipeDone(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(provider.getItemById('A').isDue, isFalse);
  });

  testWidgets('long press moves the progress bar to the subtitle and back', (
    tester,
  ) async {
    addTearDown(() => progressPlacement.value = ProgressPlacement.leading);
    await pump(tester, [due('A', 0), due('B', 1)]);
    double left() => tester.getTopLeft(find.byType(SegmentedBar)).dx;
    final inLeading = left();

    await tester.longPress(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(left(), greaterThan(inLeading));
    expect(find.byType(SegmentedBar), findsOneWidget);

    await tester.longPress(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(left(), inLeading);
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
