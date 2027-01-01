import 'package:flutter/material.dart';

import '../../models/task_activity.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import '../widgets/terminal_pane.dart';

class LogView extends StatefulWidget {
  final WorkspaceController workspace;
  final ScrollController scrollController;

  const LogView({
    super.key,
    required this.workspace,
    required this.scrollController,
  });

  @override
  State<LogView> createState() => _LogViewState();
}

class _LogViewState extends State<LogView> {
  String preset = 'Completed tasks';
  String project = '';
  String event = '';
  String period = 'Last 30 days';
  DateTimeRange? customRange;

  List<TaskActivity> get filtered {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = switch (period) {
      'Today' => today,
      'Last 7 days' => DateTime(now.year, now.month, now.day - 6),
      'Last 30 days' => DateTime(now.year, now.month, now.day - 29),
      'Custom range' => customRange?.start,
      _ => null,
    };
    final end = period == 'Custom range' && customRange != null
        ? DateTime(
            customRange!.end.year,
            customRange!.end.month,
            customRange!.end.day + 1,
          )
        : null;
    return widget.workspace.activity.where((entry) {
      if (preset == 'Completed tasks' &&
          entry.type != TaskActivityType.completed)
        return false;
      if (preset == 'Added tasks' && entry.type != TaskActivityType.added)
        return false;
      if (project.isNotEmpty &&
          (project == 'inbox'
              ? entry.projectId != null
              : entry.projectId != project))
        return false;
      if (event.isNotEmpty && entry.type.name != event) return false;
      if (start != null && entry.timestamp.isBefore(start)) return false;
      if (end != null && !entry.timestamp.isBefore(end)) return false;
      return true;
    }).toList();
  }

  String projectName(String? id) => id == null
      ? 'Inbox'
      : (widget.workspace.projectName(id).isEmpty
            ? 'Deleted project'
            : widget.workspace.projectName(id));

  Future<void> choosePeriod(String? value) async {
    if (value == null) return;
    if (value == 'Custom range') {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        initialDateRange: customRange,
      );
      if (!mounted || range == null) return;
      customRange = range;
    }
    setState(() => period = value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    final entries = filtered;
    final groups = <DateTime, List<TaskActivity>>{};
    for (final entry in entries) {
      final t = entry.timestamp;
      groups.putIfAbsent(DateTime(t.year, t.month, t.day), () => []).add(entry);
    }
    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TerminalPane(
            title: 'Activity',
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  value: preset,
                  items: [
                    for (final v in [
                      'Completed tasks',
                      'All activity',
                      'Added tasks',
                    ])
                      DropdownMenuItem(value: v, child: Text(v)),
                  ],
                  onChanged: (v) => setState(() {
                    preset = v!;
                    event = '';
                  }),
                ),
                DropdownButton<String>(
                  value: project,
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('All projects'),
                    ),
                    const DropdownMenuItem(
                      value: 'inbox',
                      child: Text('Inbox'),
                    ),
                    for (final p in widget.workspace.projects)
                      DropdownMenuItem(
                        value: p['id'] as String,
                        child: Text(p['name'] as String),
                      ),
                  ],
                  onChanged: (v) => setState(() => project = v ?? ''),
                ),
                DropdownButton<String>(
                  value: event,
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('All event types'),
                    ),
                    for (final type in TaskActivityType.values)
                      DropdownMenuItem(
                        value: type.name,
                        child: Text(type.name),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    event = v ?? '';
                    if (event.isNotEmpty) preset = 'All activity';
                  }),
                ),
                DropdownButton<String>(
                  value: period,
                  items: [
                    for (final v in [
                      'Today',
                      'Last 7 days',
                      'Last 30 days',
                      'All time',
                      'Custom range',
                    ])
                      DropdownMenuItem(value: v, child: Text(v)),
                  ],
                  onChanged: choosePeriod,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (entries.isEmpty)
            Text(
              'No activity matches these filters.',
              style: TextStyle(color: c['muted']),
            ),
          for (final group in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                '${group.key.year}-${group.key.month.toString().padLeft(2, '0')}-${group.key.day.toString().padLeft(2, '0')}',
                style: TextStyle(
                  color: c['accent'],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final entry in group.value)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 52,
                      child: Text(
                        '${entry.timestamp.hour.toString().padLeft(2, '0')}:${entry.timestamp.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(color: c['muted'], fontSize: 11),
                      ),
                    ),
                    SizedBox(
                      width: 82,
                      child: Text(
                        entry.type.name,
                        style: TextStyle(color: c['accent'], fontSize: 11),
                      ),
                    ),
                    Expanded(
                      child: Text(entry.title, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      projectName(entry.projectId),
                      style: TextStyle(color: c['muted'], fontSize: 11),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
