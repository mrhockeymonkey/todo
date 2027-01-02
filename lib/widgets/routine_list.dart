import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:reorderables/reorderables.dart';
import 'package:todo/models/category.dart';
import 'package:todo/models/routine.dart';

import 'package:todo/providers/category_provider.dart';
import 'package:todo/providers/routine_provider.dart';
import 'package:todo/widgets/routine_item.dart';

/// Every routine, grouped by category in the order the day plan shows them.
/// Routines can be dragged to reprioritise them within their category.
class RoutineList extends StatefulWidget {
  const RoutineList({super.key});

  @override
  State<StatefulWidget> createState() => RoutineListState();
}

class RoutineListState extends State<RoutineList> {
  List<(Category, List<Routine>)> _groups = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final routines = Provider.of<RoutineProvider>(context).items;
    _groups = Provider.of<CategoryProvider>(context).groupRoutines(routines);
  }

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        for (final (category, routines) in _groups)
          ReorderableSliverList(
            key: ValueKey('routine-list-${category.id}'),
            delegate: ReorderableSliverChildBuilderDelegate((
              BuildContext context,
              int index,
            ) {
              Routine routine = routines[index];

              return Dismissible(
                key: ObjectKey(routine), // see DayPlanTaskPtr for why ObjectKey
                direction: DismissDirection.startToEnd,
                onDismissed: (direction) => _handleDismiss(direction, routine),
                child: RoutineItem(
                  routine: routine,
                  category: category,
                  position: index + 1,
                ),
              );
            }, childCount: routines.length),
            onReorder:
                (oldIndex, newIndex) =>
                    _onReorder(routines, oldIndex, newIndex),
          ),
      ],
    );
  }

  void _handleDismiss(DismissDirection direction, Routine routine) {
    Provider.of<RoutineProvider>(
      context,
      listen: false,
    ).addOrUpdate(routine.done());
  }

  // Order only matters between routines of the same category, so only the
  // moved routine's category is renumbered.
  void _onReorder(List<Routine> routines, int oldIndex, int newIndex) {
    debugPrint("moved $oldIndex --> $newIndex");

    var moved = routines.removeAt(oldIndex);
    routines.insert(newIndex, moved);

    Provider.of<RoutineProvider>(context, listen: false).updateAll([
      for (final (index, item) in routines.indexed) item.copyWith(order: index),
    ]);
  }
}
