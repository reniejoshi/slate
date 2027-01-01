import 'package:flutter/material.dart';

Future<T?> showAnchoredMenu<T>(
  BuildContext context,
  List<PopupMenuEntry<T>> items,
) {
  final anchor = context.findRenderObject() as RenderBox;
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  final origin = anchor.localToGlobal(Offset.zero, ancestor: overlay);
  final rect = Rect.fromLTWH(
    origin.dx,
    origin.dy,
    anchor.size.width,
    anchor.size.height,
  );
  return showMenu<T>(
    context: context,
    position: RelativeRect.fromRect(
      Rect.fromLTWH(rect.left, rect.bottom, rect.width, 0),
      Offset.zero & overlay.size,
    ),
    items: items,
  );
}
