import 'calendar_task_surface.dart';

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
  final bool showActions;
  final VoidCallback? onToggleTimer;

  const CalendarTaskBody({
    super.key,
    required this.task,
    required this.workspace,
    required this.height,
    required this.action,
    this.showActions = false,
    this.onToggleTimer,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    final time = calendarTaskTime(task);
    final project = workspace.projectName(task.projectId);
    final priority = workspace.priority(task.priorityId);
    return LayoutBuilder(
      builder: (context, constraints) {
        final showTime = height >= 48 && constraints.maxHeight >= 30;
        final showFields = height >= 100 && constraints.maxHeight >= 75;
        final showRowActions =
            showActions && height >= 32 && constraints.maxWidth >= 80;
        return Draggable<Task>(
          data: task,
          dragAnchorStrategy: _calendarDragAnchor,
          feedback: Material(
            color: colors['surface'],
            child: CalendarTaskSurface(
              color: calendarTaskColor(context, workspace, task),
              child: Text(task.title, style: TextStyle(color: colors['text'])),
            ),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => action(task, 'edit'),
            onSecondaryTap: () => action(task, 'menu'),
            child: constraints.maxHeight < 24
                ? ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: MarkdownTitle(
                        task.title,
                        maxLines: 1,
                        style: TextStyle(
                          color: colors['text'],
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (priority != null && constraints.maxWidth >= 65)
                            GestureDetector(
                              onTap: () => action(task, 'P'),
                              child: Padding(
                                padding: const EdgeInsets.only(right: 5),
                                child: Icon(
                                  Icons.flag,
                                  size: 12,
                                  color: Color(priority.color),
                                ),
                              ),
                            ),
                          Expanded(
                            child: MarkdownTitle(
                              task.title,
                              maxLines: 1,
                              style: TextStyle(
                                color: colors['text'],
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (showRowActions && onToggleTimer != null)
                            Semantics(
                              label: 'Toggle timer',
                              button: true,
                              child: GestureDetector(
                                onTap: onToggleTimer,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: Icon(
                                    Icons.play_arrow,
                                    size: 15,
                                    color: colors['muted'],
                                  ),
                                ),
                              ),
                            ),
                          if (showRowActions)
                            Semantics(
                              label: 'Task actions',
                              button: true,
                              child: GestureDetector(
                                onTap: () => action(task, 'menu'),
                                child: Icon(
                                  Icons.more_horiz,
                                  size: 16,
                                  color: colors['muted'],
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (showTime)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            project.isEmpty || constraints.maxWidth < 180
                                ? time
                                : time + ' · ' + project,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors['muted'],
                              fontSize: 10,
                            ),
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
                  ),
          ),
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
