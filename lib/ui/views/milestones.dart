import 'package:flutter/material.dart';

import '../../state/workspace.dart';
import '../../models/task.dart';
import '../widgets/task_row.dart';
import '../widgets/terminal_pane.dart';
import '../widgets/date_label.dart';
import 'preferences.dart';

class MilestonesView extends StatefulWidget {
  final WorkspaceController workspace;
  final TaskTimer timer;
  final void Function(Task, String) action;
  final ScrollController? scrollController;
  const MilestonesView({
    super.key,
    required this.workspace,
    required this.timer,
    required this.action,
    this.scrollController,
  });
  @override
  State<MilestonesView> createState() => _MilestonesViewState();
}

class _MilestonesViewState extends State<MilestonesView> {
  bool closed = false;
  @override
  Widget build(BuildContext context) {
    final w = widget.workspace;
    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Milestones', style: TextStyle(fontSize: 34)),
          const SizedBox(height: 20),
          Row(
            children: [
              ChoiceChip(
                label: const Text('Open'),
                selected: !closed,
                onSelected: (_) => setState(() => closed = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Closed'),
                selected: closed,
                onSelected: (_) => setState(() => closed = true),
              ),
              const Spacer(),
              TerminalButton(
                '+ Milestone',
                onPressed: () async {
                  final name = await askText(context, 'Milestone title');
                  if (name == null || name.isEmpty || !context.mounted) return;
                  final date = await showDatePicker(
                    context: context,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    initialDate: DateTime.now(),
                  );
                  if (date != null) {
                    await w.addEntity('milestone', {
                      'name': name,
                      'deadline': date.toIso8601String(),
                      'closed': false,
                    });
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final m in w.milestones.where(
            (m) => (m['closed'] as bool? ?? false) == closed,
          ))
            _MilestoneCard(
              key: ValueKey(m['id']),
              item: m,
              workspace: w,
              timer: widget.timer,
              action: widget.action,
            ),
        ],
      ),
    );
  }
}

class _MilestoneCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final WorkspaceController workspace;
  final TaskTimer timer;
  final void Function(Task, String) action;
  const _MilestoneCard({
    super.key,
    required this.item,
    required this.workspace,
    required this.timer,
    required this.action,
  });
  @override
  Widget build(BuildContext context) {
    final tasks =
        workspace.tasks.where((t) => t.milestoneId == item['id']).toList()
          ..sort((a, b) => a.order.compareTo(b.order));
    final done = tasks.where((t) => t.done).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TerminalPane(
        title: item['name'] as String,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (DateTime.tryParse(item['deadline'] as String? ?? '')
                case final deadline?)
              DateLabel(
                date: deadline,
                prefix: 'Deadline  ',
                completed: item['closed'] == true,
              ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: tasks.isEmpty ? 0 : done / tasks.length,
            ),
            const SizedBox(height: 8),
            Text('$done / ${tasks.length} complete'),
            const SizedBox(height: 12),
            TerminalButton(
              item['closed'] == true ? 'Reopen' : 'Close',
              onPressed: () async {
                item['closed'] = item['closed'] != true;
                await workspace.repository.save(
                  'milestone',
                  item['id'] as String,
                  item,
                );
                workspace.refresh();
              },
            ),
            ExpansionTile(
              key: PageStorageKey('milestone-tasks-${item['id']}'),
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text('Tasks (${tasks.length})'),
              children: [
                if (tasks.isEmpty)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('No tasks assigned.'),
                  ),
                for (final entry in workspace.visibleTaskTree(tasks))
                  Padding(
                    padding: EdgeInsets.only(left: entry.$2 * 18.0),
                    child: TaskRow(
                      task: entry.$1,
                      workspace: workspace,
                      timer: timer,
                      action: action,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
