import 'project_layout.dart';

import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import '../widgets/terminal_pane.dart';
import '../widgets/task_row.dart';
import '../widgets/command_input.dart';
import '../widgets/daily_timebar.dart';
import '../widgets/task_drop_zone.dart';

class TaskView extends StatelessWidget {
  final WorkspaceController workspace;
  final TaskTimer timer;
  final void Function(Task, String) action;
  const TaskView({
    super.key,
    required this.workspace,
    required this.timer,
    required this.action,
  });
  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    final tasks = workspace.visible;
    final name = workspace.selected;
    final title = name.startsWith('project:')
        ? workspace.projectName(name.substring(8))
        : name.startsWith('priority:')
        ? workspace.priority(name.substring(9))?.name ?? 'Priority'
        : name.startsWith('milestone:')
        ? workspace.milestones
                  .where((m) => m['id'] == name.substring(10))
                  .firstOrNull!['name']
              as String
        : name;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w600,
              color: c['text'],
            ),
          ),
          const SizedBox(height: 24),
          if (workspace.selectedTasks.isNotEmpty)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${workspace.selectedTasks.length} selected'),
                TextButton(
                  onPressed: () async {
                    final id = await showDialog<String>(
                      context: context,
                      builder: (context) => SimpleDialog(
                        title: const Text('Assign milestone'),
                        children: [
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(context, ''),
                            child: const Text('No milestone'),
                          ),
                          for (final m in workspace.milestones.where(
                            (m) => m['closed'] != true,
                          ))
                            SimpleDialogOption(
                              onPressed: () =>
                                  Navigator.pop(context, m['id'] as String),
                              child: Text(m['name'] as String),
                            ),
                        ],
                      ),
                    );
                    if (id != null) {
                      await workspace.assignSelectedMilestone(
                        id.isEmpty ? null : id,
                      );
                    }
                  },
                  child: const Text('Assign milestone'),
                ),
                TextButton(
                  onPressed: () {
                    workspace.selectedTasks.clear();
                    workspace.refresh();
                  },
                  child: const Text('Clear'),
                ),
              ],
            ),
          LayoutBuilder(
            builder: (context, box) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      if (name == 'Calendar')
                        CalendarBlocks(
                          workspace: workspace,
                          taskRow: (t) => TaskRow(
                            task: t,
                            workspace: workspace,
                            timer: timer,
                            action: action,
                          ),
                        )
                      else
                        TerminalPane(
                          title: title.toUpperCase(),
                          trailing: Text(
                            '${tasks.length} TASKS',
                            style: TextStyle(color: c['muted'], fontSize: 10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (workspace.layout != 'List')
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                    workspace.layout.toUpperCase(),
                                    style: TextStyle(color: c['muted']),
                                  ),
                                ),
                              if (tasks.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 24,
                                  ),
                                  child: Text(
                                    'No tasks here yet.',
                                    style: TextStyle(color: c['muted']),
                                  ),
                                ),
                              if (workspace.layout != 'List')
                                ProjectLayout(
                                  workspace: workspace,
                                  timer: timer,
                                  action: action,
                                )
                              else
                                for (final section in _sections(tasks))
                                  _TaskSection(
                                    name: section,
                                    workspace: workspace,
                                    timer: timer,
                                    action: action,
                                    tasks: tasks
                                        .where((t) => _section(t) == section)
                                        .toList(),
                                  ),
                              const SizedBox(height: 16),
                              if (!name.startsWith('milestone:'))
                                CommandInput(workspace: workspace),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (name == 'Today' && box.maxWidth > 620) ...[
                  const SizedBox(width: 16),
                  const SizedBox(
                    width: 156,
                    child: TerminalPane(
                      title: 'TIME',
                      padding: EdgeInsets.all(12),
                      child: DailyTimebar(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _section(Task t) {
    if (workspace.group == 'Priority') {
      return workspace.priority(t.priorityId)?.name ?? 'No Priority';
    }
    if (workspace.group == 'Date') {
      return t.scheduled == null ? 'Unscheduled' : dateText(t.scheduled!);
    }
    return t.section ?? 'Tasks';
  }

  List<String> _sections(List<Task> tasks) =>
      tasks.isEmpty ? [] : tasks.map(_section).toSet().toList();
}

class _TaskSection extends StatefulWidget {
  final String name;
  final WorkspaceController workspace;
  final TaskTimer timer;
  final void Function(Task, String) action;
  final List<Task> tasks;
  const _TaskSection({
    required this.name,
    required this.workspace,
    required this.timer,
    required this.action,
    required this.tasks,
  });
  @override
  State<_TaskSection> createState() => _TaskSectionState();
}

class _TaskSectionState extends State<_TaskSection> {
  final expansion = ExpansibleController();
  WorkspaceController get workspace => widget.workspace;
  String get name => widget.name;
  List<Task> get tasks => widget.tasks;
  TaskTimer get timer => widget.timer;
  void Function(Task, String) get action => widget.action;

  Map<String, dynamic> get fields {
    if (workspace.group == 'Priority') {
      return {
        'priorityId': workspace.priorities
            .where((p) => p.name == name)
            .firstOrNull
            ?.id,
      };
    }
    if (workspace.group == 'Date') {
      return {'scheduled': DateTime.tryParse(name)?.toIso8601String()};
    }
    return {'section': name == 'Tasks' ? null : name};
  }

  @override
  void dispose() {
    expansion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DragTarget<Task>(
    onAcceptWithDetails: (d) {
      workspace.dropTask(d.data, fields: fields);
    },
    builder: (context, candidates, rejected) {
      if (candidates.isNotEmpty && !expansion.isExpanded) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) expansion.expand();
        });
      }
      return ExpansionTile(
        controller: expansion,
        initiallyExpanded: true,
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: Text(
          name.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            color: context.slate['muted'],
            backgroundColor: candidates.isEmpty
                ? null
                : context.slate['highlight'],
          ),
        ),
        children: [
          for (final entry in nestTasks(tasks)) ...[
            TaskDropZone(
              workspace: workspace,
              beforeId: entry.$1.id,
              fields: fields,
            ),
            Padding(
              padding: EdgeInsets.only(left: 18.0 * entry.$2),
              child: TaskRow(
                task: entry.$1,
                workspace: workspace,
                timer: timer,
                action: action,
              ),
            ),
          ],
          TaskDropZone(workspace: workspace, fields: fields),
        ],
      );
    },
  );
}

class CalendarBlocks extends StatefulWidget {
  final WorkspaceController workspace;
  final Widget Function(Task) taskRow;
  const CalendarBlocks({
    super.key,
    required this.workspace,
    required this.taskRow,
  });
  @override
  State<CalendarBlocks> createState() => _CalendarBlocksState();
}

class _CalendarBlocksState extends State<CalendarBlocks> {
  DateTime day = DateTime.now();
  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    final overdue = widget.workspace.tasks
        .where(
          (t) =>
              !t.done &&
              t.scheduled != null &&
              DateTime(
                t.scheduled!.year,
                t.scheduled!.month,
                t.scheduled!.day,
              ).isBefore(
                DateTime.now().copyWith(
                  hour: 0,
                  minute: 0,
                  second: 0,
                  millisecond: 0,
                  microsecond: 0,
                ),
              ),
        )
        .toList();
    return Column(
      children: [
        TerminalPane(
          title: 'OVERDUE',
          child: Column(
            children: [
              if (overdue.isEmpty)
                Text('No overdue tasks', style: TextStyle(color: c['muted'])),
              for (final t in overdue) widget.taskRow(t),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TerminalPane(
          title: 'CALENDAR / BACKLOG',
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(
                      () => day = day.subtract(const Duration(days: 1)),
                    ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(dateText(day), textAlign: TextAlign.center),
                  ),
                  IconButton(
                    onPressed: () =>
                        setState(() => day = day.add(const Duration(days: 1))),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              for (var hour = 0; hour < 24; hour++)
                _HourSlot(
                  day: day,
                  hour: hour,
                  workspace: widget.workspace,
                  taskRow: widget.taskRow,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HourSlot extends StatelessWidget {
  final DateTime day;
  final int hour;
  final WorkspaceController workspace;
  final Widget Function(Task) taskRow;
  const _HourSlot({
    required this.day,
    required this.hour,
    required this.workspace,
    required this.taskRow,
  });
  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    final tasks = workspace.tasks.where(
      (t) =>
          !t.done &&
          t.scheduled != null &&
          sameDay(t.scheduled!, day) &&
          t.scheduled!.hour == hour,
    );
    return DragTarget<Task>(
      onAcceptWithDetails: (d) => workspace.edit(d.data, {
        'scheduled': DateTime(
          day.year,
          day.month,
          day.day,
          hour,
        ).toIso8601String(),
      }),
      builder: (context, candidates, rejected) => Container(
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          color: candidates.isEmpty ? null : c['highlight'],
          border: Border(top: BorderSide(color: c['border'])),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                '${hour.toString().padLeft(2, '0')}:00',
                style: TextStyle(color: c['muted'], fontSize: 11),
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  for (final t in tasks)
                    _ResizableTask(
                      task: t,
                      workspace: workspace,
                      child: taskRow(t),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResizableTask extends StatefulWidget {
  final Task task;
  final WorkspaceController workspace;
  final Widget child;
  const _ResizableTask({
    required this.task,
    required this.workspace,
    required this.child,
  });
  @override
  State<_ResizableTask> createState() => _ResizableTaskState();
}

class _ResizableTaskState extends State<_ResizableTask> {
  double delta = 0;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      widget.child,
      MouseRegion(
        cursor: SystemMouseCursors.resizeUpDown,
        child: GestureDetector(
          onVerticalDragUpdate: (d) => setState(() => delta += d.delta.dy),
          onVerticalDragEnd: (_) {
            final minutes = (widget.task.minutes + delta.round()).clamp(
              1,
              1440,
            );
            widget.workspace.edit(widget.task, {'minutes': minutes});
            setState(() => delta = 0);
          },
          child: Text(
            '··· ${(widget.task.minutes + delta.round()).clamp(1, 1440)}m ···',
            style: TextStyle(color: context.slate['muted'], fontSize: 10),
          ),
        ),
      ),
    ],
  );
}
