import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:todo/celebration/swipe_away.dart';
import 'package:todo/models/category.dart';
import 'package:todo/models/routine.dart';
import 'package:todo/providers/category_provider.dart';
import 'package:todo/providers/routine_provider.dart';
import 'package:todo/screens/routine_detail_screen.dart';

/// A day plan tile for each category that has routines due, in category order.
class RoutineTiles extends StatelessWidget {
  const RoutineTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final routines = Provider.of<RoutineProvider>(context).items;
    final categoryProvider = Provider.of<CategoryProvider>(context);

    // Keyed by the resolved category id, so routines whose category has been
    // deleted join the ones that never had one.
    final categories = <String?, Category>{};
    final grouped = <String?, List<Routine>>{};
    for (final routine in routines) {
      final category = categoryProvider.getCategoryOrDefault(
        routine.categoryId,
      );
      categories[category.id] = category;
      (grouped[category.id] ??= []).add(routine);
    }

    final ordered =
        categories.values.toList()..sort((a, b) => a.order.compareTo(b.order));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final category in ordered)
          if (grouped[category.id]!.any((r) => r.isDue))
            RoutineCategoryTile(
              key: ValueKey('routines-${category.id}'),
              category: category,
              routines: grouped[category.id]!,
            ),
      ],
    );
  }
}

/// The routines of one category.
///
/// It focuses on one due routine at a time, which can be marked done (check
/// button or swipe) or swapped for the next due routine. The leading ring has a
/// segment per routine, filled in as routines are done (not due). Finishing the
/// last due one swipes the tile away and runs the completion lines.
class RoutineCategoryTile extends StatefulWidget {
  final Category category;

  /// Every routine in the category, at least one of them due.
  final List<Routine> routines;

  const RoutineCategoryTile({
    super.key,
    required this.category,
    required this.routines,
  });

  @override
  State<RoutineCategoryTile> createState() => _RoutineCategoryTileState();
}

class _RoutineCategoryTileState extends State<RoutineCategoryTile> {
  int _focusIndex = 0;
  // Set while the tile swipes away, when further taps are ignored.
  bool _leaving = false;
  final _swipeAway = GlobalKey<SwipeAwayState>();

  @override
  Widget build(BuildContext context) {
    final due = widget.routines.where((r) => r.isDue).toList();
    final focused = due[_focusIndex % due.length];
    final others = due.length - 1;
    // White or black, whichever reads on the category colour.
    final foreground =
        ThemeData.estimateBrightnessForColor(widget.category.color) ==
                Brightness.dark
            ? Colors.white
            : Colors.black87;
    final faded = foreground.withValues(alpha: 0.35);

    return SwipeAway(
      key: _swipeAway,
      gapBelow: 0,
      // A Material rather than ListTile.tileColor, so the colour slides away
      // with the tile and the tap ripple draws on top of it.
      child: Material(
        color: widget.category.color,
        child: ListTile(
          textColor: foreground,
          iconColor: foreground,
          leading: SegmentedRing(
            done: widget.routines.length - due.length,
            total: widget.routines.length,
            filled: foreground,
            empty: faded,
          ),
          // Only the title slides on swipe; the ring, subtitle and buttons stay
          // put. The clip stops the sliding text drawing over the buttons.
          title: ClipRect(
            child: Dismissible(
              key: const ValueKey('routine-title'),
              direction: DismissDirection.startToEnd,
              // Mark the focused routine done but never dismiss the title.
              confirmDismiss: (_) async {
                _markDone(focused);
                return false;
              },
              child: SizedBox(
                // The whole title row is the swipe target, not just the text.
                width: double.infinity,
                child: Text(focused.title),
              ),
            ),
          ),
          subtitle: Text(
            style: TextStyle(color: foreground),
            others > 0
                ? "${widget.category.title} · + $others routine${others == 1 ? "" : "s"}"
                : widget.category.title,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.check),
                tooltip: "Mark done",
                onPressed: () => _markDone(focused),
              ),
              IconButton(
                icon: const Icon(Icons.swap_horiz),
                disabledColor: faded,
                tooltip: "Next routine",
                onPressed:
                    due.length < 2
                        ? null
                        : () => setState(
                          () =>
                              _focusIndex =
                                  (_focusIndex % due.length + 1) % due.length,
                        ),
              ),
            ],
          ),
          onTap:
              () => Navigator.of(
                context,
              ).pushNamed(RoutineDetailScreen.routeName, arguments: focused.id),
        ),
      ),
    );
  }

  // The focus index is kept, so once the done routine leaves the due list the
  // focus moves on to the routine that followed it.
  Future<void> _markDone(Routine routine) async {
    if (_leaving) return;
    final provider = Provider.of<RoutineProvider>(context, listen: false);
    final last = widget.routines.where((r) => r.isDue).length == 1;
    if (!last) {
      await provider.addOrUpdate(routine.done());
      return;
    }
    // Saving removes the tile, so it swipes away first. The routine is saved
    // even if the tile is disposed part way through.
    _leaving = true;
    await _swipeAway.currentState?.play();
    await provider.addOrUpdate(routine.done());
    // Still here only if something else in the category has become due.
    if (!mounted) return;
    _swipeAway.currentState?.reset();
    _leaving = false;
  }
}

/// A ring split into [total] equal segments, the first [done] of which are
/// filled.
class SegmentedRing extends StatelessWidget {
  final int done;
  final int total;

  final Color filled;
  final Color empty;

  const SegmentedRing({
    super.key,
    required this.done,
    required this.total,
    required this.filled,
    required this.empty,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 36,
      child: CustomPaint(
        painter: _SegmentedRingPainter(
          done: done,
          total: total,
          filled: filled,
          empty: empty,
        ),
      ),
    );
  }
}

class _SegmentedRingPainter extends CustomPainter {
  static const double _strokeWidth = 4;
  static const double _gap = 0.25; // radians between segments

  final int done;
  final int total;
  final Color filled;
  final Color empty;

  _SegmentedRingPainter({
    required this.done,
    required this.total,
    required this.filled,
    required this.empty,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(_strokeWidth / 2);
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _strokeWidth
          ..strokeCap = total == 1 ? StrokeCap.butt : StrokeCap.round;

    final sweep = 2 * pi / total;
    // A lone segment is a closed circle, so it has no gap to leave.
    final drawn = total == 1 ? sweep : sweep - _gap;
    for (var i = 0; i < total; i++) {
      paint.color = i < done ? filled : empty;
      // Start at the top and run clockwise.
      final start = -pi / 2 + i * sweep + (total == 1 ? 0 : _gap / 2);
      canvas.drawArc(arcRect, start, drawn, false, paint);
    }
  }

  @override
  bool shouldRepaint(_SegmentedRingPainter old) =>
      old.done != done ||
      old.total != total ||
      old.filled != filled ||
      old.empty != empty;
}
