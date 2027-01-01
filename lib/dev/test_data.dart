import 'package:flutter/material.dart';
import 'package:todo/date.dart';
import 'package:todo/models/category.dart';
import 'package:todo/models/priority.dart';
import 'package:todo/models/repeat_schedule.dart';
import 'package:todo/models/routine.dart';
import 'package:todo/models/task.dart';
import 'package:todo/providers/category_provider.dart';
import 'package:todo/providers/db_item.dart';
import 'package:todo/providers/provider_base.dart';
import 'package:todo/providers/routine_provider.dart';
import 'package:todo/providers/task_provider.dart';

/// Replaces every task, routine and category with a fixed set for trying the
/// app out. Only offered in the dev flavor.
///
/// Each of the default category and two others gets three tasks due today and
/// a few routines, some of them already done.
Future<void> resetTestData({
  required TaskProvider tasks,
  required RoutineProvider routines,
  required CategoryProvider categories,
}) async {
  // Tasks go before the categories they point at, and come back after them.
  await _clear(tasks);
  await _clear(routines);
  await _clear(categories);

  await categories.updateAll(_categories);
  await routines.updateAll(_routines());
  await tasks.updateAll(_tasks());
}

Future<void> _clear<T extends DbItem>(ProviderBase<T> provider) async {
  // Load first, so that saved items not yet in memory are deleted too.
  await provider.fetch();
  for (final id in provider.itemsMap.keys.toList()) {
    await provider.delete(id, notify: false);
  }
}

const _home = 'test-home';
const _health = 'test-health';

const _categories = [
  Category(
    id: _home,
    name: 'Home',
    iconName: 'home',
    color: Colors.green,
    order: 0,
  ),
  Category(
    id: _health,
    name: 'Health',
    iconName: 'bowl',
    color: Colors.purple,
    order: 1,
  ),
];

List<Task> _tasks() {
  const titles = <String?, List<String>>{
    null: ['Reply to emails', 'Renew passport', 'Book train tickets'],
    _home: ['Fix the leaky tap', 'Order light bulbs', 'Hang the pictures'],
    _health: ['Book the dentist', 'Pick up prescription', 'Plan meals'],
  };
  const priorities = [
    Priority.urgent,
    Priority.important,
    Priority.notImportant,
  ];
  final today = Date.now();

  var order = 0;
  return [
    for (final MapEntry(key: categoryId, value: names) in titles.entries)
      for (var i = 0; i < names.length; i++)
        Task(
          id: 'test-task-$order',
          title: names[i],
          categoryId: categoryId,
          dueDate: today,
          priority: priorities[i],
          order: order++,
        ),
  ];
}

List<Routine> _routines() {
  // Title and whether it has already been done.
  const titles = <String?, List<(String, bool)>>{
    null: [('Check calendar', false), ('Tidy desk', false), ('Back up', true)],
    _home: [
      ('Water plants', false),
      ('Vacuum', false),
      ('Take the bins out', true),
      ('Change the bedding', true),
    ],
    _health: [
      ('Stretch', false),
      ('Take vitamins', false),
      ('Go for a walk', false),
      ('Drink water', false),
      ('Floss', true),
    ],
  };

  var order = 0;
  return [
    for (final MapEntry(key: categoryId, value: entries) in titles.entries)
      for (final (title, done) in entries)
        _routine('test-routine-$order', title, categoryId, order++, done),
  ];
}

Routine _routine(
  String id,
  String title,
  String? categoryId,
  int order,
  bool done,
) {
  final routine = Routine(
    id: id,
    title: title,
    categoryId: categoryId,
    order: order,
    // Weekly, so that the done ones stay done for a while.
    schedule: RepeatSchedule(periodType: const PeriodType.weeks()),
    // Due now.
    nextDueDateTime: Date.now(),
  );
  return done ? routine.done() : routine;
}
