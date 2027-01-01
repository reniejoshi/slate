import 'package:flutter/material.dart';

import '../../state/workspace.dart';
import 'hex_color_field.dart';
import 'project_icons.dart';
import 'terminal_pane.dart';

Future<void> showProjectActions(
  BuildContext context,
  WorkspaceController workspace, [
  Map<String, dynamic>? project,
]) => showDialog<void>(
  context: context,
  builder: (_) => _ProjectActions(workspace: workspace, project: project),
);

class _ProjectActions extends StatefulWidget {
  final WorkspaceController workspace;
  final Map<String, dynamic>? project;
  const _ProjectActions({required this.workspace, this.project});

  @override
  State<_ProjectActions> createState() => _ProjectActionsState();
}

class _ProjectActionsState extends State<_ProjectActions> {
  late final Map<String, dynamic>? activeView =
      widget.workspace.selected == 'project:${widget.project?['id']}'
      ? widget.workspace.views
            .where((v) => v['id'] == widget.workspace.activeViewId)
            .firstOrNull
      : null;
  late String layout =
      (activeView ?? widget.project)?['layout'] as String? ?? 'List';
  late String group =
      (activeView ?? widget.project)?['group'] as String? ?? 'None';
  late String sort =
      (activeView ?? widget.project)?['sort'] as String? ?? 'Manual';
  late String slice =
      (activeView ?? widget.project)?['slice'] as String? ?? 'None';
  late String name = widget.project?['name'] as String? ?? '';
  late String color = widget.project?['color'] as String? ?? 'A3BE8C';
  late String icon = widget.project?['icon'] as String? ?? 'folder';
  final form = GlobalKey<FormState>();
  String? expandedSetting;

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    final project = <String, dynamic>{
      ...?widget.project,
      'id': widget.project?['id'] ?? widget.workspace.newId(),
      'name': name.trim(),
      'color': color.replaceAll('#', '').toUpperCase(),
      'icon': icon,
      if (activeView == null) 'layout': layout,
      if (activeView == null) 'group': group,
      if (activeView == null) 'sort': sort,
      if (activeView == null) 'slice': slice,
    };
    await widget.workspace.saveProject(project);
    if (activeView != null) {
      await widget.workspace.saveView({
        ...activeView!,
        'layout': layout,
        'group': group,
        'sort': sort,
        'slice': slice,
      });
    }
    if (widget.workspace.selected == 'project:${project['id']}') {
      widget.workspace.configure(
        layout: layout,
        group: group,
        sort: sort,
        slice: slice,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete project?'),
        content: const Text('Tasks will remain in the workspace.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.workspace.deleteProject(widget.project!['id'] as String);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.project == null ? 'Create project' : 'Project actions'),
    content: SizedBox(
      width: 360,
      child: Form(
        key: form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                initialValue: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a name'
                    : null,
                onSaved: (value) => name = value!,
              ),
              const SizedBox(height: 12),
              HexColorField(
                initial: parseHex(color) ?? 0xffa3be8c,
                onChanged: (value) =>
                    setState(() => color = colorHex(Color(value))),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text('Project icon'),
                  const SizedBox(width: 12),
                  Builder(
                    builder: (buttonContext) => IconButton(
                      tooltip: 'Choose project icon',
                      icon: Icon(
                        projectIcon(icon),
                        color: Color(parseHex(color) ?? 0xffa3be8c),
                      ),
                      onPressed: () async {
                        final selected = await pickProjectIcon(
                          buttonContext,
                          Color(parseHex(color) ?? 0xffa3be8c),
                        );
                        if (selected != null && mounted) {
                          setState(() => icon = selected);
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TerminalPane(
                title: 'View settings',
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    for (final setting in [
                      ('View type', layout, ['List', 'Table', 'Board']),
                      (
                        'Group by',
                        group,
                        ['None', 'Priority', 'Date', 'Section'],
                      ),
                      (
                        'Sort by',
                        sort,
                        ['Manual', 'Priority', 'Title', 'Date'],
                      ),
                      ('Slice by', slice, WorkspaceController.sliceFields),
                    ])
                      _SettingChoice(
                        label: setting.$1,
                        value: setting.$2,
                        options: setting.$3,
                        expanded: expandedSetting == setting.$1,
                        onToggle: () => setState(() {
                          expandedSetting = expandedSetting == setting.$1
                              ? null
                              : setting.$1;
                        }),
                        onSelected: (value) => setState(() {
                          if (setting.$1 == 'View type') layout = value;
                          if (setting.$1 == 'Group by') group = value;
                          if (setting.$1 == 'Sort by') sort = value;
                          if (setting.$1 == 'Slice by') slice = value;
                          expandedSetting = null;
                        }),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      if (widget.project != null)
        TextButton(onPressed: delete, child: const Text('Delete')),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: save, child: const Text('Save')),
    ],
  );
}

class _SettingChoice extends StatelessWidget {
  final String label, value;
  final List<String> options;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<String> onSelected;

  const _SettingChoice({
    required this.label,
    required this.value,
    required this.options,
    required this.expanded,
    required this.onToggle,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextButton(
        onPressed: onToggle,
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(decoration: TextDecoration.none),
              ),
            ),
            Text(
              value,
              style: const TextStyle(decoration: TextDecoration.none),
            ),
            Icon(expanded ? Icons.expand_less : Icons.expand_more),
          ],
        ),
      ),
      if (expanded)
        for (final option in options)
          TextButton(
            onPressed: () => onSelected(option),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                option,
                style: const TextStyle(decoration: TextDecoration.none),
              ),
            ),
          ),
    ],
  );
}
