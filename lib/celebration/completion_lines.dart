import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:todo/celebration/circuit_animation.dart';
import 'package:todo/celebration/circuit_settings.dart';

/// The day plan's completion lines, with the same settings, for a swiped row
/// that leaves no done item behind: they end at the bottom of [source].
///
/// They are drawn in the overlay, so they carry on after the row is removed.
void showCompletionLines(
  BuildContext context, {
  required Rect source,
  required Color colour,
}) {
  final options =
      context.read<CircuitSettings?>()?.options ?? const CircuitOptions();
  final end = Rect.fromLTWH(
    source.left,
    source.bottom - options.thickness / 2,
    source.width,
    0,
  );

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder:
        (_) => CircuitAnimation(
          options: options,
          request: CircuitRequest(
            taskId: "swipe-away",
            colour: colour,
            source: source,
          ),
          resolveTarget: () => end,
          onLanded: HapticFeedback.mediumImpact,
          onFinished: () => entry.remove(),
        ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
}
