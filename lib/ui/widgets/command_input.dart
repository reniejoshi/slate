import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/task_capture.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'terminal_pane.dart';
import 'markdown_shortcuts.dart';

class CommandInput extends StatefulWidget {
  final WorkspaceController workspace;
  const CommandInput({super.key, required this.workspace});
  @override
  State<CommandInput> createState() => _CommandInputState();
}

class _CommandInputState extends State<CommandInput> {
  final controller = TextEditingController();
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

  void pick(String marker, String name) {
    final match = RegExp(r'([!#])([^!#\s]*)$').firstMatch(controller.text);
    if (match == null) return;
    controller.text =
        '${controller.text.substring(0, match.start)}$marker$name ';
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
    setState(() {
      mode = '';
    });
  }

  Future<void> submit() async {
    final capture = TaskCapture.parse(
      controller.text,
      widget.workspace.priorities,
      widget.workspace.projects,
    );
    var title = capture.title;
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
      priorityId: capture.priorityId,
      minutes: capture.minutes,
      projectId:
          capture.projectId ??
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
        TerminalOutline(
          color: c['border'],
          child: ColoredBox(
            color: c['canvas'],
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
                  child: MarkdownShortcuts(
                    controller: controller,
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
                ),
                IconButton(
                  tooltip: 'Add task',
                  onPressed: submit,
                  icon: Icon(Icons.keyboard_return, color: c['muted']),
                ),
              ],
            ),
          ),
        ),
        if (mode == '!')
          for (final p in widget.workspace.priorities.where(
            (p) => p.name.toLowerCase().contains(query.toLowerCase()),
          ))
            ListTile(
              dense: true,
              title: Text('! ${p.name}'),
              onTap: () => pick('!', p.name),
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
              onTap: () => pick('#', p['name'] as String),
            ),
      ],
    );
  }
}
