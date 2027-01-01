import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';

Color calendarTaskColor(
  BuildContext context,
  WorkspaceController workspace,
  Task task,
) => workspace.projectColor(task.projectId) ?? context.slate['accent'];

String calendarTaskTime(Task task) {
  final start = task.scheduled?.toLocal();
  if (start == null || task.allDay) return '';
  String clock(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  final duration = task.blockMinutes ?? task.minutes;
  return duration == null
      ? clock(start)
      : '${clock(start)}–${clock(start.add(Duration(minutes: duration)))}';
}

class CalendarTaskSurface extends StatelessWidget {
  final Color color;
  final Widget child;
  final EdgeInsets padding;

  const CalendarTaskSurface({
    super.key,
    required this.color,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(9, 4, 5, 4),
  });

  @override
  Widget build(BuildContext context) {
    final surface = context.slate['surface'];
    final fill = Color.alphaBlend(color.withValues(alpha: 0.20), surface);
    final radius = BorderRadius.circular(6);
    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: radius,
          border: Border.all(color: color.withValues(alpha: 0.38)),
        ),
        child: Stack(
          children: [
            Padding(padding: padding, child: child),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 3,
              child: IgnorePointer(child: ColoredBox(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}
