import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import '../widgets/command_input.dart';
import '../widgets/date_label.dart';
import '../widgets/quick_task_input.dart';
import '../widgets/calendar_blocks.dart';
import '../widgets/daily_timebar.dart';
import '../widgets/task_drop_zone.dart';
import '../widgets/task_row.dart';
import '../widgets/terminal_pane.dart';
import '../widgets/labeled_icon_button.dart';
import '../widgets/project_slice_layout.dart';
import 'project_layout.dart';

class TaskView extends StatelessWidget {
  final WorkspaceController workspace;
  final TaskTimer timer;
  final ScrollController scrollController;
  final void Function(Task, String) action;
  const TaskView({
    super.key,
    required this.workspace,
    required this.timer,
    required this.scrollController,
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
      controller: scrollController,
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
          ProjectSliceLayout(
            workspace: workspace,
            child: LayoutBuilder(
              builder: (context, box) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        if (name == 'Calendar')
                          CalendarBlocks(
                            workspace: workspace,
                            action: action,
                            taskRow: (t) => TaskRow(
                              task: t,
                              workspace: workspace,
                              timer: timer,
                              action: action,
                            ),
                          )
                        else if (name.startsWith('project:') &&
                            workspace.group == 'None')
                          if (workspace.layout == 'List')
                            _ProjectSectionPanes(
                              sections: _sections(tasks),
                              tasks: tasks,
                              workspace: workspace,
                              timer: timer,
                              action: action,
                            )
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ProjectLayout(
                                  workspace: workspace,
                                  timer: timer,
                                  action: action,
                                ),
                                const SizedBox(height: 16),
                                if (workspace.quickAdd == null)
                                  CommandInput(workspace: workspace),
                              ],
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
                                if (!name.startsWith('milestone:') &&
                                    workspace.quickAdd == null)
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
          ),
        ],
      ),
    );
  }

  String _section(Task t) {
    return workspace.sectionFor(t);
  }

  List<String> _sections(List<Task> tasks) {
    if (workspace.selected.startsWith('project:') &&
        workspace.group == 'None') {
      return workspace.displayProjectSections(workspace.selected.substring(8));
    }
    final sections = tasks.map(_section).toSet().toList();
    if (sections.isEmpty && workspace.quickAdd != null) {
      sections.add(workspace.quickAdd!.section);
    }
    return sections;
  }
}

class _ProjectSectionPanes extends StatelessWidget {
  final List<String> sections;
  final List<Task> tasks;
  final WorkspaceController workspace;
  final TaskTimer timer;
  final void Function(Task, String) action;

  const _ProjectSectionPanes({
    required this.sections,
    required this.tasks,
    required this.workspace,
    required this.timer,
    required this.action,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final section in sections)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _TaskSection(
            key: ValueKey(section),
            name: section,
            workspace: workspace,
            timer: timer,
            action: action,
            tasks: tasks
                .where((task) => (task.section ?? 'Tasks') == section)
                .toList(),
          ),
        ),
      const SizedBox(height: 16),
      if (workspace.quickAdd == null) CommandInput(workspace: workspace),
    ],
  );
}

class _TaskSection extends StatefulWidget {
  final String name;
  final WorkspaceController workspace;
  final TaskTimer timer;
  final void Function(Task, String) action;
  final List<Task> tasks;
  const _TaskSection({
    super.key,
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
  bool paneExpanded = true;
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
      return {
        'scheduled': DateTime.tryParse(name)?.toIso8601String(),
        'allDay': true,
      };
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
      final quick = workspace.quickAdd;
      final addingHere = quick?.section == name;
      if ((candidates.isNotEmpty || addingHere) && !expansion.isExpanded) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) expansion.expand();
        });
      }
      final children = <Widget>[
        if (addingHere && quick!.atTop) QuickTaskInput(workspace: workspace),
        for (final entry in workspace.visibleTaskTree(tasks)) ...[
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
        if (addingHere && !quick!.atTop) QuickTaskInput(workspace: workspace),
      ];
      if (workspace.selected.startsWith('project:') &&
          workspace.group == 'None') {
        if ((candidates.isNotEmpty || addingHere) && !paneExpanded) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => paneExpanded = true);
          });
        }
        return TerminalPane(
          title: name,
          trailing: LabeledIconButton(
            label: paneExpanded ? 'Collapse section' : 'Expand section',
            onPressed: () => setState(() => paneExpanded = !paneExpanded),
            icon: Icon(paneExpanded ? Icons.expand_less : Icons.expand_more),
          ),
          child: paneExpanded
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                )
              : const SizedBox.shrink(),
        );
      }
      return ExpansionTile(
        controller: expansion,
        initiallyExpanded: true,
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: workspace.group == 'Date' && DateTime.tryParse(name) != null
            ? DateLabel(
                date: DateTime.parse(name),
                style: const TextStyle(fontSize: 11),
              )
            : Text(
                name.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  color: context.slate['muted'],
                  backgroundColor: candidates.isEmpty
                      ? null
                      : context.slate['highlight'],
                ),
              ),
        children: children,
      );
    },
  );
}
