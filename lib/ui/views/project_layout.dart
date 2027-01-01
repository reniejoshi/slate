import '../widgets/labeled_icon_button.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/task.dart';
import '../../state/workspace.dart';
import '../widgets/task_row.dart';
import '../widgets/terminal_pane.dart';
import '../widgets/task_drop_zone.dart';
import '../widgets/markdown_title.dart';
import '../widgets/task_inline_editor.dart';
import '../widgets/date_label.dart';
import '../widgets/quick_task_input.dart';
import '../../models/theme.dart';

class ProjectLayout extends StatelessWidget {
  final WorkspaceController workspace;
  final TaskTimer timer;
  final void Function(Task, String) action;
  final String? tableSection;
  const ProjectLayout({
    super.key,
    required this.workspace,
    required this.timer,
    required this.action,
    this.tableSection,
  });

  @override
  Widget build(BuildContext context) {
    final tasks = workspace.visible
        .where(
          (task) =>
              tableSection == null || (task.section ?? '') == tableSection,
        )
        .toList();
    if (workspace.layout == 'Table') {
      if (tableSection == null &&
          workspace.selected.startsWith('project:') &&
          workspace.group == 'None') {
        final sections = workspace.displayProjectSections(
          workspace.selected.substring(8),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final section in sections)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TerminalPane(
                  title: section,
                  child: ProjectLayout(
                    workspace: workspace,
                    timer: timer,
                    action: action,
                    tableSection: section,
                  ),
                ),
              ),
          ],
        );
      }
      final quickAdd = workspace.quickAdd;
      final addingHere =
          quickAdd != null &&
          (tableSection == null || quickAdd.section == tableSection);
      final fields = <String, dynamic>{
        if (tableSection != null)
          'section': tableSection?.isEmpty ?? true ? null : tableSection,
      };
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (addingHere && quickAdd.atTop)
              SizedBox(width: 420, child: QuickTaskInput(workspace: workspace)),
            DataTable(
              dataRowMaxHeight: double.infinity,
              columns: const [
                DataColumn(label: Text('Task')),
                DataColumn(label: Text('Priority')),
                DataColumn(label: Text('Scheduled')),
                DataColumn(label: Text('Estimate')),
              ],
              rows: [
                for (final t
                    in workspace
                        .visibleTaskTree(tasks)
                        .map((entry) => entry.$1))
                  DataRow(
                    key: ValueKey(t.id),
                    color: workspace.selectedTasks.contains(t.id)
                        ? WidgetStatePropertyAll(context.slate['highlight'])
                        : null,
                    cells: [
                      DataCell(
                        workspace.editingTaskId == t.id
                            ? SizedBox(
                                width: 420,
                                child: TaskInlineEditor(
                                  key: ValueKey(t.id),
                                  task: t,
                                  workspace: workspace,
                                ),
                              )
                            : MouseRegion(
                                onEnter: (_) => workspace.hoveredTaskId = t.id,
                                onExit: (_) {
                                  if (workspace.hoveredTaskId == t.id) {
                                    workspace.hoveredTaskId = null;
                                  }
                                },
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TaskDropZone(
                                      workspace: workspace,
                                      beforeId: t.id,
                                      fields: fields,
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (workspace.tasks.any(
                                          (child) => child.parentId == t.id,
                                        ))
                                          LabeledIconButton(
                                            label: 'Toggle subtasks',
                                            onPressed: () =>
                                                workspace.toggleSubtasks(t.id),
                                            icon: Icon(
                                              workspace.collapsedTasks.contains(
                                                    t.id,
                                                  )
                                                  ? Icons.arrow_drop_up
                                                  : Icons.arrow_drop_down,
                                            ),
                                          ),
                                        Draggable<Task>(
                                          data: t,
                                          feedback: Material(
                                            child: Text(t.title),
                                          ),
                                          child: MarkdownTitle(
                                            t.title,
                                            style: TextStyle(
                                              color: context.slate['text'],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                        onTap: workspace.editingTaskId == t.id
                            ? null
                            : () {
                                if (HardwareKeyboard.instance.isShiftPressed) {
                                  workspace.toggleTaskSelection(t.id);
                                } else {
                                  workspace.beginTaskEdit(t.id);
                                }
                              },
                      ),
                      DataCell(
                        Text(workspace.priority(t.priorityId)?.name ?? '—'),
                        onTap: () => action(t, 'P'),
                      ),
                      DataCell(
                        t.scheduled == null
                            ? const SizedBox.shrink()
                            : DateLabel(date: t.scheduled!, completed: t.done),
                        onTap: () => action(t, 'D'),
                      ),
                      DataCell(
                        Text(t.minutes == null ? '—' : '${t.minutes}m'),
                        onTap: () => action(t, 'T'),
                      ),
                    ],
                  ),
              ],
            ),
            SizedBox(
              width: 250,
              child: TaskDropZone(workspace: workspace, fields: fields),
            ),
            if (addingHere && !quickAdd.atTop)
              SizedBox(width: 420, child: QuickTaskInput(workspace: workspace)),
          ],
        ),
      );
    }
    final sections = workspace.selected.startsWith('project:')
        ? workspace.displayProjectSections(workspace.selected.substring(8))
        : <String>{
            if (tasks.isEmpty) '',
            ...tasks.map((t) => t.section ?? ''),
          }.toList();
    if (sections.isEmpty) sections.add('');
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final section in sections)
            _BoardColumn(
              section: section,
              workspace: workspace,
              timer: timer,
              action: action,
            ),
        ],
      ),
    );
  }
}

class _BoardColumn extends StatelessWidget {
  final String section;
  final WorkspaceController workspace;
  final TaskTimer timer;
  final void Function(Task, String) action;
  const _BoardColumn({
    required this.section,
    required this.workspace,
    required this.timer,
    required this.action,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 12),
    child: DragTarget<Task>(
      onAcceptWithDetails: (d) => workspace.dropTask(
        d.data,
        fields: {'section': section.isEmpty ? null : section},
      ),
      builder: (context, candidates, _) => SizedBox(
        width: 260,
        child: TerminalPane(
          title: section,
          child: Column(
            children: [
              if (workspace.quickAdd?.section == section &&
                  workspace.quickAdd!.atTop)
                QuickTaskInput(workspace: workspace),
              for (final t
                  in workspace
                      .visibleTaskTree(workspace.visible)
                      .map((entry) => entry.$1)
                      .where((t) => (t.section ?? '') == section)) ...[
                TaskDropZone(
                  workspace: workspace,
                  beforeId: t.id,
                  fields: {'section': section.isEmpty ? null : section},
                ),
                TaskRow(
                  task: t,
                  workspace: workspace,
                  timer: timer,
                  action: action,
                ),
              ],
              TaskDropZone(
                workspace: workspace,
                fields: {'section': section.isEmpty ? null : section},
              ),
              if (workspace.quickAdd?.section == section &&
                  !workspace.quickAdd!.atTop)
                QuickTaskInput(workspace: workspace),
            ],
          ),
        ),
      ),
    ),
  );
}
