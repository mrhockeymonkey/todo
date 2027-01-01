import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:todo/date.dart';
import 'package:todo/models/task.dart';
import 'package:todo/providers/category_provider.dart';
import 'package:todo/providers/db_item.dart';
import 'package:todo/providers/provider_base.dart';
import 'package:todo/providers/routine_provider.dart';
import 'package:todo/providers/task_provider.dart';
import 'package:todo/screens/settings_screen.dart';

/// Keeps items in memory instead of hitting Localstore.
mixin _InMemory<T extends DbItem> on ProviderBase<T> {
  @override
  Future fetch() async {}

  @override
  Future addOrUpdate(T item, {bool notify = true}) async {
    itemsMap[item.id!] = item;
  }

  @override
  Future delete(String id, {bool notify = true}) async {
    itemsMap.remove(id);
  }
}

class _Tasks extends TaskProvider with _InMemory<Task> {
  _Tasks() : super(tableName: "tasks");
}

class _Routines extends RoutineProvider with _InMemory {
  _Routines() : super(tableName: "routines");
}

class _Categories extends CategoryProvider with _InMemory {
  _Categories() : super(tableName: "categories");
}

void main() {
  late _Tasks tasks;
  late _Routines routines;
  late _Categories categories;

  Future<void> pump(WidgetTester tester, {bool? showDevOptions}) async {
    tasks = _Tasks()..itemsMap['old'] = const Task(id: 'old', title: 'Old');
    routines = _Routines();
    categories = _Categories();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TaskProvider>.value(value: tasks),
          ChangeNotifierProvider<RoutineProvider>.value(value: routines),
          ChangeNotifierProvider<CategoryProvider>.value(value: categories),
        ],
        child: MaterialApp(
          home: SettingsScreen(showDevOptions: showDevOptions),
        ),
      ),
    );
  }

  testWidgets('is not offered outside the dev flavor', (tester) async {
    await pump(tester);

    expect(find.text('Reset test data'), findsNothing);
  });

  testWidgets('cancelling keeps the existing data', (tester) async {
    await pump(tester, showDevOptions: true);

    await tester.tap(find.text('Reset test data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();

    expect(tasks.itemsMap.keys, ['old']);
  });

  testWidgets('replaces the data after confirming', (tester) async {
    await pump(tester, showDevOptions: true);

    await tester.tap(find.text('Reset test data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('RESET'));
    await tester.pumpAndSettle();

    expect(tasks.itemsMap.containsKey('old'), isFalse);
    expect(categories.items.map((c) => c.name), ['Home', 'Health']);
    for (final id in [null, ...categories.items.map((c) => c.id)]) {
      final due = tasks.getByDate(Date.now()).where((t) => t.categoryId == id);
      expect(due, hasLength(3));

      final own = routines.items.where((r) => r.categoryId == id);
      expect(own.where((r) => r.isDue), isNotEmpty);
      expect(own.where((r) => !r.isDue), isNotEmpty);
    }
  });
}
