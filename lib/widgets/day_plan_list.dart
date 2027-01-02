import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:reorderables/reorderables.dart';
import 'package:todo/models/day_plan_task_ptr.dart';
import 'package:todo/models/day_plan_base.dart';
import 'package:todo/models/task.dart';
import 'package:todo/providers/task_provider.dart';
import 'package:todo/date.dart';
import 'package:todo/widgets/routine_tiles.dart';

class DayPlanList extends StatefulWidget {
  final Date date;

  /// Whether to show the due routines, between the open and done tasks.
  final bool showRoutines;

  const DayPlanList({super.key, required this.date, this.showRoutines = false});

  @override
  State<StatefulWidget> createState() => DayPlanListState();
}

class DayPlanListState extends State<DayPlanList> {
  bool _includeOutstanding = false;
  List<DayPlanBase> _dayPlanItems = [];

  @override
  void didChangeDependencies() {
    debugPrint("DidChangeDependencies: ${_toStringCustom()}");
    super.didChangeDependencies();

    if (widget.date == Date.now()) {
      _includeOutstanding = true;
    }

    final taskProvider = Provider.of<TaskProvider>(context);

    _dayPlanItems =
        taskProvider
            .getByDate(widget.date)
            .map<DayPlanBase>((task) => DayPlanTaskPtr(task: task))
            .toList();

    _dayPlanItems.sort(DayPlanBase.compare);
  }

  @override
  Widget build(BuildContext context) {
    final open = _dayPlanItems.where((item) => !item.isDone).toList();
    final done = _dayPlanItems.where((item) => item.isDone).toList();

    return SliverMainAxisGroup(
      slivers: [
        _buildReorderableList(open),
        if (widget.showRoutines)
          const SliverToBoxAdapter(child: RoutineTiles()),
        // Done items are numbered after the open ones.
        _buildReorderableList(done, firstOrder: open.length),
      ],
    );
  }

  Widget _buildReorderableList(List<DayPlanBase> items, {int firstOrder = 0}) =>
      ReorderableSliverList(
        delegate: ReorderableSliverChildBuilderDelegate(
          (BuildContext context, int index) => items[index].build(context),
          childCount: items.length,
        ),
        onReorder:
            (oldIndex, newIndex) =>
                _onReorder(items, oldIndex, newIndex, firstOrder),
      );

  void _onReorder(
    List<DayPlanBase> items,
    int oldIndex,
    int newIndex,
    int firstOrder,
  ) {
    debugPrint("moved $oldIndex --> $newIndex");

    var moved = items.removeAt(oldIndex);
    items.insert(newIndex, moved);

    var next = firstOrder;
    List<Task> updatedTasks = [];

    for (var item in items) {
      debugPrint("${item.toString()} is now $next");

      if (item is DayPlanTaskPtr) {
        updatedTasks.add(item.task.copyWith(order: next));
      }

      next++;
    }

    Provider.of<TaskProvider>(context, listen: false).updateAll(updatedTasks);
  }

  String _toStringCustom() =>
      "$runtimeType (${widget.date.toString()}) ${_includeOutstanding ? "(Today)" : ""}";
}
