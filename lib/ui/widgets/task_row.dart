import 'labeled_icon_button.dart';
import 'task_hover_keys.dart';
import 'markdown_title.dart';
import 'date_label.dart';
import 'task_inline_editor.dart';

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
    if (workspace.editingTaskId == task.id) {
      return TaskInlineEditor(
        key: ValueKey(task.id),
        task: task,
        workspace: workspace,
      );
    }
    final c = context.slate;
    final priority = workspace.priority(task.priorityId);
    final color = priority == null ? c['muted'] : Color(priority.color);
    return TaskHoverKeys(
      task: task,
      action: action,
      onHoverChanged: (hovering) {
        if (hovering) {
          workspace.hoveredTaskId = task.id;
        } else if (workspace.hoveredTaskId == task.id) {
          workspace.hoveredTaskId = null;
        }
      },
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
          onFocusChange: (focused) {
            if (focused) {
              workspace.focusedTaskId = task.id;
            } else if (workspace.focusedTaskId == task.id) {
              workspace.focusedTaskId = null;
            }
          },
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            if (HardwareKeyboard.instance.isControlPressed ||
                HardwareKeyboard.instance.isAltPressed ||
                HardwareKeyboard.instance.isMetaPressed) {
              return KeyEventResult.ignored;
            }
            if (event.logicalKey == LogicalKeyboardKey.space &&
                !HardwareKeyboard.instance.isControlPressed &&
                !HardwareKeyboard.instance.isAltPressed &&
                !HardwareKeyboard.instance.isMetaPressed) {
              return KeyEventResult.handled;
            }
            final key = event.logicalKey.keyLabel.toUpperCase();
            if (HardwareKeyboard.instance.isShiftPressed && key != 'D') {
              return KeyEventResult.ignored;
            }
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
              onTap: () {
                if (HardwareKeyboard.instance.isShiftPressed) {
                  workspace.toggleTaskSelection(task.id);
                } else {
                  workspace.beginTaskEdit(task.id);
                }
              },
              onDoubleTap: () => action(task, 'edit'),
              child: Container(
                color: workspace.selectedTasks.contains(task.id)
                    ? c['highlight']
                    : null,
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                    if (workspace.tasks.any((t) => t.parentId == task.id))
                      LabeledIconButton(
                        label: workspace.collapsedTasks.contains(task.id)
                            ? 'Expand subtasks'
                            : 'Collapse subtasks',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => workspace.toggleSubtasks(task.id),
                        icon: Icon(
                          workspace.collapsedTasks.contains(task.id)
                              ? Icons.arrow_drop_up
                              : Icons.arrow_drop_down,
                          size: 20,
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
                              if (priority != null)
                                _Badge(
                                  '[!${priority.name.toUpperCase()}]',
                                  color,
                                  () => action(task, 'P'),
                                ),
                              for (final label in task.labels)
                                _Badge(
                                  '@$label',
                                  c['muted'],
                                  () => action(task, 'L'),
                                ),
                              if (task.scheduled != null)
                                DateLabel(
                                  date: task.scheduled!,
                                  completed: task.done,
                                  style: const TextStyle(fontSize: 11),
                                  onTap: () => action(task, 'D'),
                                ),
                              if (task.deadline != null)
                                DateLabel(
                                  date: task.deadline!,
                                  prefix: 'Due ',
                                  completed: task.done,
                                  style: const TextStyle(fontSize: 11),
                                  onTap: () => action(task, 'deadline'),
                                ),
                              if (task.minutes != null)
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
                    ListenableBuilder(
                      listenable: timer,
                      builder: (context, _) => LabeledIconButton(
                        label: timer.isPlaying(task)
                            ? 'Pause timebox'
                            : 'Play timebox',
                        visualDensity: VisualDensity.compact,
                        onPressed: task.done ? null : () => timer.toggle(task),
                        icon: Icon(
                          timer.isPlaying(task)
                              ? Icons.pause
                              : Icons.play_arrow,
                          size: 17,
                          color: c['accent'],
                        ),
                      ),
                    ),
                    LabeledIconButton(
                      label: 'Task actions',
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
