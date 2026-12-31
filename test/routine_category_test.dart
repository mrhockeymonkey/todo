import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:todo/date.dart';
import 'package:todo/models/category.dart';
import 'package:todo/models/repeat_schedule.dart';
import 'package:todo/models/routine.dart';
import 'package:todo/providers/category_provider.dart';
import 'package:todo/providers/routine_provider.dart';
import 'package:todo/screens/routine_detail_screen.dart';

/// Keeps routines in memory instead of hitting Localstore.
class _FakeRoutineProvider extends RoutineProvider {
  _FakeRoutineProvider() : super(tableName: "routines");

  @override
  Future addOrUpdate(Routine item, {bool notify = true}) async {
    itemsMap[item.id!] = item;
    if (notify) notifyListeners();
  }
}

void main() {
  final routine = Routine(
    id: 'r',
    title: 'Vacuum',
    categoryId: 'home',
    schedule: RepeatSchedule(),
    order: 3,
    isFlagged: true,
  ).copyWith(nextDueDateTime: Date.now());

  test('category survives JSON, done and reordering', () {
    expect(Routine.fromJson(routine.toJson()).categoryId, 'home');
    expect(routine.done().categoryId, 'home');
    expect(routine.copyWith(order: 1).categoryId, 'home');
  });

  testWidgets('picking a category leaves a due routine due', (tester) async {
    final routines = _FakeRoutineProvider()..itemsMap['r'] = routine;
    final categories = CategoryProvider(tableName: "categories")
      ..itemsMap['garden'] = const Category(id: 'garden', name: 'Garden');
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<RoutineProvider>.value(value: routines),
          ChangeNotifierProvider.value(value: categories),
        ],
        child: MaterialApp(
          onGenerateRoute:
              (_) => MaterialPageRoute(
                settings: const RouteSettings(arguments: 'r'),
                builder: (_) => const RoutineDetailScreen(),
              ),
        ),
      ),
    );

    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garden'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    final saved = routines.getItemById('r');
    expect(saved.categoryId, 'garden');
    expect(saved.isDue, isTrue);
    expect(saved.dueDate, routine.dueDate);
    expect(saved.order, 3);
    expect(saved.isFlagged, isTrue);
  });
}
