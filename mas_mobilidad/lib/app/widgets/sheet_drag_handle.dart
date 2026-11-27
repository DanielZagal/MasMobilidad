/// Module: app/widgets/sheet_drag_handle.dart
/// Responsibility: Standard bottom-sheet drag affordance shared by all
///   +Movilidad modal sheets for consistent, recognizable UI chrome.
/// +Movilidad Spec Alignment:
///   - Section 4 & 5: Icon-free visual affordance using palette contrast.
library;

import 'package:flutter/material.dart';

/// Small rounded bar signalling that a bottom sheet can be dragged/dismissed.
class SheetDragHandle extends StatelessWidget {
  /// Base foreground color (rendered semi-transparent).
  final Color color;

  /// Creates a [SheetDragHandle] tinted with [color].
  const SheetDragHandle({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 44,
        height: 5,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: color.withAlpha(110),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}
