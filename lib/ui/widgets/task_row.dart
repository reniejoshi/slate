import 'task_hover_keys.dart';
import 'markdown_title.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';

class TaskRow extends StatelessWidget {
  final Task task;
  final WorkspaceController workspace;
  final TaskTimer timer;
  final void Function(Task, String) action;
  const TaskRow({
    super.key,
    required this.task,
    required this.workspace,
    required this.timer,
    required this.action,
  });
  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    final priority = workspace.priority(task.priorityId);
    final color = priority == null ? c['muted'] : Color(priority.color);
    return TaskHoverKeys(
      task: task,
      action: action,
      child: Draggable<Task>(
        data: task,
        feedback: Material(
          color: c['surface'],
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(task.title),
          ),
        ),
        child: Focus(
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            final key = event.logicalKey.keyLabel.toUpperCase();
            if (['P', 'L', 'D', 'T'].contains(key)) {
              action(
                task,
                key == 'D' && HardwareKeyboard.instance.isShiftPressed
                    ? 'deadline'
                    : key,
              );
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Builder(
            builder: (context) => InkWell(
              onTap: () => Focus.of(context).requestFocus(),
              onDoubleTap: () => action(task, 'edit'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      tooltip: 'Select for bulk actions',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => workspace.toggleTaskSelection(task.id),
                      icon: Icon(
                        workspace.selectedTasks.contains(task.id)
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        size: 16,
                        color: c['muted'],
                      ),
                    ),
                    InkWell(
                      onTap: () => workspace.edit(task, {'done': !task.done}),
                      child: Text(
                        task.done ? '[x]' : '[ ]',
                        style: TextStyle(
                          color: color,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MarkdownTitle(
                            task.title,
                            style: TextStyle(
                              fontSize: 15,
                              color: task.done ? c['muted'] : c['text'],
                              decoration: task.done
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 8,
                            runSpacing: 5,
                            children: [
                              _Badge(
                                priority == null
                                    ? '[–] Priority'
                                    : '[!${priority.name.toUpperCase()}]',
                                color,
                                () => action(task, 'P'),
                              ),
                              for (final label in task.labels)
                                _Badge(
                                  '@$label',
                                  c['muted'],
                                  () => action(task, 'L'),
                                ),
                              _Badge(
                                task.scheduled == null
                                    ? '[D] Date'
                                    : dateText(task.scheduled!),
                                c['muted'],
                                () => action(task, 'D'),
                              ),
                              if (task.deadline != null)
                                _Badge(
                                  'Due ${dateText(task.deadline!)}',
                                  c['muted'],
                                  () => action(task, 'deadline'),
                                ),
                              _Badge(
                                '◷ ${task.minutes}m',
                                c['muted'],
                                () => action(task, 'T'),
                              ),
                              if (task.actualSeconds > 0)
                                _Badge(
                                  'Actual ${task.actualSeconds}s',
                                  c['muted'],
                                  () => action(task, 'T'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Timebox',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => timer.start(task),
                      icon: Icon(
                        Icons.play_arrow,
                        size: 17,
                        color: c['accent'],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Task actions',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => action(task, 'menu'),
                      icon: Icon(Icons.more_horiz, size: 18, color: c['muted']),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  final VoidCallback tap;
  const _Badge(this.text, this.color, this.tap);
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: tap,
    child: Text(text, style: TextStyle(color: color, fontSize: 11)),
  );
}
