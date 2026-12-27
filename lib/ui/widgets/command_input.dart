import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';

class CommandInput extends StatefulWidget {
  final WorkspaceController workspace;
  const CommandInput({super.key, required this.workspace});
  @override
  State<CommandInput> createState() => _CommandInputState();
}

class _CommandInputState extends State<CommandInput> {
  final controller = TextEditingController();
  String? priorityId, projectId;
  DateTime? date;
  String query = '';
  String mode = '';
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void changed(String value) {
    final match = RegExp(r'([!#])([^!#\s]*)$').firstMatch(value);
    setState(() {
      date = null;
      mode = match?.group(1) ?? '';
      query = match?.group(2) ?? '';
      for (final phrase in [
        'today',
        'tomorrow',
        'next mon',
        'next tue',
        'next wed',
        'next thu',
        'next fri',
      ]) {
        if (value.toLowerCase().endsWith(' $phrase')) {
          date = parseDate(phrase, DateTime.now());
        }
      }
    });
  }

  void pick(String marker, String name, {String? priority, String? project}) {
    final match = RegExp(r'([!#])([^!#\s]*)$').firstMatch(controller.text);
    if (match == null) return;
    controller.text =
        '${controller.text.substring(0, match.start)}$marker$name ';
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
    setState(() {
      priorityId = priority ?? priorityId;
      projectId = project ?? projectId;
      mode = '';
    });
  }

  Future<void> submit() async {
    var title = controller.text.trim();
    final priority = widget.workspace.priority(priorityId);
    if (priority != null) title = title.replaceAll('!${priority.name}', ' ');
    final project = widget.workspace.projectName(projectId);
    if (project.isNotEmpty) title = title.replaceAll('#$project', ' ');
    title = title.replaceAll(RegExp(r'(?:^|\s)[!#]\S+'), ' ').trim();
    if (date != null) {
      title = title
          .replaceFirst(
            RegExp(
              r'\s+(today|tomorrow|next (mon|tue|wed|thu|fri))$',
              caseSensitive: false,
            ),
            '',
          )
          .trim();
    }
    if (title.isEmpty) return;
    await widget.workspace.addTask(
      title,
      priorityId: priorityId,
      projectId:
          projectId ??
          (widget.workspace.selected.startsWith('project:')
              ? widget.workspace.selected.substring(8)
              : null),
      scheduled:
          date ??
          (widget.workspace.selected == 'Today' ? DateTime.now() : null),
    );
    if (!mounted) return;
    controller.clear();
    setState(() {
      priorityId = null;
      projectId = null;
      date = null;
      mode = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: c['canvas'],
            border: Border.all(color: c['border']),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  '+',
                  style: TextStyle(color: c['accent'], fontSize: 20),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: changed,
                  onSubmitted: (_) => submit(),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    hintText: 'Capture a task...  ! priority  # project',
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Add task',
                onPressed: submit,
                icon: Icon(Icons.keyboard_return, color: c['muted']),
              ),
            ],
          ),
        ),
        if (mode == '!')
          for (final p in widget.workspace.priorities.where(
            (p) => p.name.toLowerCase().contains(query.toLowerCase()),
          ))
            ListTile(
              dense: true,
              title: Text('! ${p.name}'),
              onTap: () => pick('!', p.name, priority: p.id),
            ),
        if (mode == '#')
          for (final p in widget.workspace.projects.where(
            (p) => (p['name'] as String).toLowerCase().contains(
              query.toLowerCase(),
            ),
          ))
            ListTile(
              dense: true,
              title: Text('# ${p['name']}'),
              onTap: () =>
                  pick('#', p['name'] as String, project: p['id'] as String),
            ),
      ],
    );
  }
}
