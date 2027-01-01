import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:todo/celebration/swipe_away.dart';
import 'package:todo/models/category.dart';
import 'package:todo/models/routine.dart';
import 'package:todo/providers/category_provider.dart';
import 'package:todo/providers/routine_provider.dart';
import 'package:todo/screens/routine_detail_screen.dart';

// TEMPORARY: both placements of the progress bar, for comparison. Long press
// any tile to switch. Remove once one is chosen.
enum ProgressPlacement { leading, subtitle }

final progressPlacement = ValueNotifier(ProgressPlacement.leading);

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
/// button or swipe) or swapped for the next due routine. The progress bar has a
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
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: progressPlacement,
    builder: (context, _, _) => _buildTile(context),
  );

  Widget _buildTile(BuildContext context) {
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
    final bar = SegmentedBar(
      done: widget.routines.length - due.length,
      total: widget.routines.length,
      filled: foreground,
      empty: faded,
    );
    final subtitle = Text(
      others > 0
          ? "${widget.category.title} · + $others routine${others == 1 ? "" : "s"}"
          : widget.category.title,
      style: TextStyle(color: foreground),
    );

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
          leading: SizedBox(
            width: 40,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.category.icon),
                if (progressPlacement.value == ProgressPlacement.leading) ...[
                  const SizedBox(height: 6),
                  bar,
                ],
              ],
            ),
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
          subtitle:
              progressPlacement.value == ProgressPlacement.subtitle
                  ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [subtitle, const SizedBox(height: 6), bar],
                  )
                  : subtitle,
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
          onLongPress:
              () =>
                  progressPlacement.value =
                      progressPlacement.value == ProgressPlacement.leading
                          ? ProgressPlacement.subtitle
                          : ProgressPlacement.leading,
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

/// A bar split into [total] equal segments, the first [done] of which are
/// filled.
class SegmentedBar extends StatelessWidget {
  final int done;
  final int total;
  final Color filled;
  final Color empty;

  const SegmentedBar({
    super.key,
    required this.done,
    required this.total,
    required this.filled,
    required this.empty,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 5,
      child: CustomPaint(
        painter: _SegmentedBarPainter(
          done: done,
          total: total,
          filled: filled,
          empty: empty,
        ),
      ),
    );
  }
}

class _SegmentedBarPainter extends CustomPainter {
  static const double _maxGap = 3;

  final int done;
  final int total;
  final Color filled;
  final Color empty;

  _SegmentedBarPainter({
    required this.done,
    required this.total,
    required this.filled,
    required this.empty,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    // The gaps narrow when there are many segments, so the segments stay
    // visible on a short bar.
    final gap = min(_maxGap, size.width / total / 4);
    final width = (size.width - gap * (total - 1)) / total;
    final paint = Paint();
    for (var i = 0; i < total; i++) {
      paint.color = i < done ? filled : empty;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * (width + gap), 0, width, size.height),
          Radius.circular(size.height / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SegmentedBarPainter old) =>
      old.done != done ||
      old.total != total ||
      old.filled != filled ||
      old.empty != empty;
}
