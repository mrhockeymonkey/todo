import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:todo/celebration/completion_lines.dart';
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
/// It focuses on one due routine at a time, which can be marked done (swipe
/// right anywhere on the tile) or swapped for the next due routine. With more
/// than one routine, a progress bar has a segment for each, filled in as
/// routines are done (not due).
///
/// A swipe slides away just the title, as the tile is staying. Swiping the last
/// due routine takes the whole tile, like a task, and runs the completion lines
/// in the category colour.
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

class _RoutineCategoryTileState extends State<RoutineCategoryTile>
    with SingleTickerProviderStateMixin {
  // How far the title has been swiped, as a fraction of its width.
  late final _titleSlide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  final _titleKey = GlobalKey();
  // Set while a swiped title is on its way out, when more drags are ignored.
  bool _completing = false;
  int _focusIndex = 0;
  // Set once swiped away, until the routine has been saved.
  bool _dismissed = false;

  @override
  void dispose() {
    _titleSlide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A dismissed Dismissible must not be built again.
    if (_dismissed) return const SizedBox.shrink();

    final due = widget.routines.where((r) => r.isDue).toList();
    final focused = due[_focusIndex % due.length];
    // White or black, whichever reads on the category colour.
    final foreground =
        ThemeData.estimateBrightnessForColor(widget.category.color) ==
                Brightness.dark
            ? Colors.white
            : Colors.black87;
    final faded = foreground.withValues(alpha: 0.35);
    // A Material rather than ListTile.tileColor, so the colour slides away
    // with the tile and the tap ripple draws on top of it.
    final tile = Material(
      color: widget.category.color,
      child: ListTile(
        textColor: foreground,
        iconColor: foreground,
        leading: Icon(widget.category.icon),
        // The bar goes under the title rather than in the subtitle, which would
        // make the tile taller than a task's.
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The clip stops the sliding title drawing over the button.
            ClipRect(
              key: _titleKey,
              child: SlideTransition(
                position: Tween(
                  begin: Offset.zero,
                  end: const Offset(1, 0),
                ).animate(_titleSlide),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(focused.title),
                ),
              ),
            ),
            if (widget.routines.length > 1) ...[
              const SizedBox(height: 6),
              SegmentedBar(
                done: widget.routines.length - due.length,
                total: widget.routines.length,
                filled: foreground,
                empty: faded,
              ),
            ],
          ],
        ),
        trailing: IconButton(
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
        onTap:
            () => Navigator.of(
              context,
            ).pushNamed(RoutineDetailScreen.routeName, arguments: focused.id),
      ),
    );

    // Only the last due routine takes the tile with it.
    if (due.length == 1) {
      return Dismissible(
        key: const ValueKey('routine-swipe'),
        direction: DismissDirection.startToEnd,
        confirmDismiss: (_) async {
          // Start the lines while the tile is still laid out, as for tasks.
          _showLines();
          return true;
        },
        onDismissed: (_) async {
          setState(() => _dismissed = true);
          await _markDone(focused);
          // Still here only if something else in the category has become due.
          if (mounted) setState(() => _dismissed = false);
        },
        child: tile,
      );
    }
    // Dismissible can only move what it detects swipes on, so sliding just the
    // title takes a drag detector of its own.
    return GestureDetector(
      onHorizontalDragUpdate: _dragTitle,
      onHorizontalDragEnd: (details) => _releaseTitle(details, focused),
      onHorizontalDragCancel: () {
        if (!_completing) _titleSlide.reverse();
      },
      child: tile,
    );
  }

  double get _titleWidth => _titleKey.currentContext!.size!.width;

  void _dragTitle(DragUpdateDetails details) {
    if (_completing) return;
    // The controller stops at zero, so dragging left does nothing.
    _titleSlide.value += details.primaryDelta! / _titleWidth;
  }

  // Completes the routine if the title was dragged far enough or flung, with
  // the same thresholds as Dismissible. The title then slides back in.
  Future<void> _releaseTitle(DragEndDetails details, Routine routine) async {
    if (_completing) return;
    final velocity = details.primaryVelocity ?? 0;
    final flung = velocity >= 700 && _titleSlide.value > 0;
    if (velocity <= -700 || (!flung && _titleSlide.value < 0.4)) {
      _titleSlide.reverse();
      return;
    }
    _completing = true;
    // Read now: the routine is saved even if the tile is disposed mid slide.
    final provider = Provider.of<RoutineProvider>(context, listen: false);
    await _titleSlide.forward().orCancel.catchError((_) {});
    await provider.addOrUpdate(routine.done());
    if (!mounted) return;
    _completing = false;
    _titleSlide.reverse();
  }

  // The focus index is kept, so once the done routine leaves the due list the
  // focus moves on to the routine that followed it.
  Future<void> _markDone(Routine routine) => Provider.of<RoutineProvider>(
    context,
    listen: false,
  ).addOrUpdate(routine.done());

  // There's no done item for the lines to run to, so they end at the bottom of
  // the list, just above the tab bar.
  void _showLines() {
    final box = context.findRenderObject() as RenderBox;
    final list =
        Scrollable.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    showCompletionLines(
      context,
      source: box.localToGlobal(Offset.zero) & box.size,
      endY:
          list?.localToGlobal(list.size.bottomLeft(Offset.zero)).dy ??
          MediaQuery.sizeOf(context).height,
      colour: widget.category.color,
    );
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
