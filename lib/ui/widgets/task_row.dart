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

class TaskRow extends StatefulWidget {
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
  State<TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<TaskRow> {
  bool hovering = false;
  final rowKey = GlobalKey();
  Task get task => widget.task;
  WorkspaceController get workspace => widget.workspace;
  TaskTimer get timer => widget.timer;
  void Function(Task, String) get action => widget.action;

  @override
  void didUpdateWidget(covariant TaskRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (workspace.keyboardTaskId == task.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = rowKey.currentContext;
        if (mounted && context != null && workspace.keyboardTaskId == task.id) {
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOut,
            alignmentPolicy: workspace.keyboardDirection > 0
                ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
                : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          );
        }
      });
    }
  }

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
    final project = workspace.selected.startsWith('project:');
    final active = project && workspace.keyboardTaskId == task.id;
    return MouseRegion(
      onEnter: project ? (_) => setState(() => hovering = true) : null,
      onExit: project ? (_) => setState(() => hovering = false) : null,
      child: TaskHoverKeys(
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
                  key: rowKey,
                  color: workspace.selectedTasks.contains(task.id) || active
                      ? c['highlight']
                      : null,
                  padding: EdgeInsets.symmetric(vertical: project ? 6 : 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (project)
                        SizedBox(
                          width: 10,
                          child: Text(
                            active ? '▌' : '',
                            style: TextStyle(color: c['accent'], fontSize: 13),
                          ),
                        ),
                      InkWell(
                        onTap: () => workspace.edit(task, {'done': !task.done}),
                        child: Text(
                          task.done ? '[x]' : '[ ]',
                          style: TextStyle(
                            color: project
                                ? Color.lerp(c['text'], color, .65)
                                : color,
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
                        child: _TaskTitleAndMetadata(
                          task: task,
                          workspace: workspace,
                          action: action,
                          project: project,
                        ),
                      ),
                      if (!project || hovering || active)
                        ListenableBuilder(
                          listenable: timer,
                          builder: (context, _) => LabeledIconButton(
                            label: timer.isPlaying(task)
                                ? 'Pause timebox'
                                : 'Play timebox',
                            visualDensity: VisualDensity.compact,
                            onPressed: task.done
                                ? null
                                : () => timer.toggle(task),
                            icon: Icon(
                              timer.isPlaying(task)
                                  ? Icons.pause
                                  : Icons.play_arrow,
                              size: 17,
                              color: c['accent'],
                            ),
                          ),
                        ),
                      if (!project || hovering || active)
                        LabeledIconButton(
                          label: 'Task actions',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => action(task, 'menu'),
                          icon: Icon(
                            Icons.more_horiz,
                            size: 18,
                            color: c['muted'],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskTitleAndMetadata extends StatelessWidget {
  final Task task;
  final WorkspaceController workspace;
  final void Function(Task, String) action;
  final bool project;

  const _TaskTitleAndMetadata({
    required this.task,
    required this.workspace,
    required this.action,
    required this.project,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    final title = MarkdownTitle(
      task.title,
      softenEmoji: project,
      style: TextStyle(
        fontSize: 15,
        color: task.done ? c['muted'] : c['text'],
        decoration: task.done ? TextDecoration.lineThrough : null,
      ),
    );
    final metadata = _TaskMetadata(
      task: task,
      workspace: workspace,
      action: action,
      hidePriority: project,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (project && workspace.compactRows && constraints.maxWidth >= 650) {
          return Row(
            children: [
              Expanded(child: title),
              const SizedBox(width: 16),
              Flexible(
                child: Align(alignment: Alignment.centerRight, child: metadata),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title,
            if ((!project && task.priorityId != null) ||
                task.labels.isNotEmpty ||
                task.scheduled != null ||
                task.deadline != null ||
                task.minutes != null ||
                task.actualSeconds > 0) ...[
              SizedBox(height: project ? 2 : 7),
              metadata,
            ],
          ],
        );
      },
    );
  }
}

class _TaskMetadata extends StatelessWidget {
  final Task task;
  final WorkspaceController workspace;
  final void Function(Task, String) action;
  final bool hidePriority;
  const _TaskMetadata({
    required this.task,
    required this.workspace,
    required this.action,
    required this.hidePriority,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    final priority = workspace.priority(task.priorityId);
    final tokens = <Widget>[
      if (!hidePriority && priority != null)
        _Badge(
          '[!${priority.name.toUpperCase()}]',
          Color(priority.color),
          () => action(task, 'P'),
        ),
      for (final label in task.labels)
        _Badge('@$label', c['muted'], () => action(task, 'L')),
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
        _Badge('◷ ${task.minutes}m', c['muted'], () => action(task, 'T')),
      if (task.actualSeconds > 0)
        _Badge(
          'Actual ${task.actualSeconds}s',
          c['muted'],
          () => action(task, 'T'),
        ),
    ];
    return Wrap(
      spacing: 5,
      runSpacing: 3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < tokens.length; i++) ...[
          if (i > 0)
            Text('·', style: TextStyle(color: c['muted'], fontSize: 11)),
          tokens[i],
        ],
      ],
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
