import 'package:flutter/material.dart';
import 'package:todo/models/category.dart';
import 'package:todo/screens/routine_detail_screen.dart';
import 'package:todo/models/routine.dart';

class RoutineItem extends StatelessWidget {
  final Routine routine;
  final Category category;

  /// The routine's priority within its category, starting at 1.
  final int position;

  const RoutineItem({
    super.key,
    required this.routine,
    required this.category,
    required this.position,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _buildIcon(context),
      title: Text(routine.title),
      subtitle: Text(routine.dueWhen),
      onTap:
          () => Navigator.of(
            context,
          ).pushNamed(RoutineDetailScreen.routeName, arguments: routine.id),
    );
  }

  /// The category icon, with the position over its bottom right corner.
  Widget _buildIcon(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SizedBox(
      height: 40,
      width: 40,
      child: Stack(
        children: [
          Center(child: Icon(category.icon, color: category.color, size: 28)),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: colors.surface,
                shape: const StadiumBorder(),
              ),
              child: Text(
                "$position",
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
