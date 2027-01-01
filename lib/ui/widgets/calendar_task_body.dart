import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'markdown_title.dart';
import 'date_label.dart';

Offset _calendarDragAnchor(
  Draggable<Object> draggable,
  BuildContext context,
  Offset position,
) {
  final height = context
      .findAncestorWidgetOfExactType<CalendarTaskBody>()
      ?.height;
  final inset = height != null && height < 40 ? 5.0 : 8.0;
  return childDragAnchorStrategy(draggable, context, position) +
      Offset(0, inset);
}

class CalendarTaskBody extends StatelessWidget {
  final Task task;
  final WorkspaceController workspace;
  final double height;
  final void Function(Task, String) action;

  const CalendarTaskBody({
    super.key,
    required this.task,
    required this.workspace,
    required this.height,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    return LayoutBuilder(
      builder: (context, constraints) {
        final showFields = height >= 56;
        final showPriority =
            !showFields && height >= 34 && constraints.maxWidth >= 150;
        final priority = workspace.priority(task.priorityId);
        return Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Draggable<Task>(
                      data: task,
                      dragAnchorStrategy: _calendarDragAnchor,
                      feedback: Material(
                        color: colors['surface'],
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(task.title),
                        ),
                      ),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onDoubleTap: () => action(task, 'menu'),
                        onSecondaryTap: () => action(task, 'menu'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ClipRect(
                              child: MarkdownTitle(
                                task.title,
                                style: TextStyle(
                                  color: colors['text'],
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (showPriority && priority != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 72),
                      child: _Field(
                        label: '[!${priority.name}]',
                        color: Color(priority.color),
                        onTap: () => action(task, 'P'),
                      ),
                    ),
                  if (height >= 32 && constraints.maxWidth >= 60)
                    Tooltip(
                      message: 'Task actions',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => action(task, 'menu'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(
                            Icons.more_horiz,
                            size: 16,
                            color: colors['muted'],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (showFields)
              SizedBox(
                height: 18,
                child: _CalendarFields(
                  task: task,
                  workspace: workspace,
                  action: action,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CalendarFields extends StatelessWidget {
  final Task task;
  final WorkspaceController workspace;
  final void Function(Task, String) action;
  const _CalendarFields({
    required this.task,
    required this.workspace,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    final priority = workspace.priority(task.priorityId);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (priority != null)
            _Field(
              label: '[!${priority.name}]',
              color: Color(priority.color),
              onTap: () => action(task, 'P'),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: DateLabel(
              date: task.scheduled!,
              style: const TextStyle(fontSize: 10),
              onTap: () => action(task, 'D'),
            ),
          ),
          if (task.deadline != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: DateLabel(
                date: task.deadline!,
                prefix: 'Due ',
                style: const TextStyle(fontSize: 10),
                onTap: () => action(task, 'deadline'),
              ),
            ),
          for (final label in task.labels)
            _Field(
              label: '@$label',
              color: colors['muted'],
              onTap: () => action(task, 'L'),
            ),
          if (task.projectId != null)
            _Field(
              label: '#${workspace.projectName(task.projectId)}',
              color: colors['muted'],
              onTap: () => action(task, 'assign'),
            ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _Field({required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontSize: 10),
      ),
    ),
  );
}
