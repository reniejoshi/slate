import 'labeled_icon_button.dart';

import 'package:flutter/material.dart';

import '../../state/workspace.dart';
import 'hex_color_field.dart';
import 'project_icons.dart';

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
  late String name = widget.project?['name'] as String? ?? '';
  late String color = widget.project?['color'] as String? ?? 'A3BE8C';
  late String icon = widget.project?['icon'] as String? ?? 'folder';
  final form = GlobalKey<FormState>();

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    await widget.workspace.saveProject({
      ...?widget.project,
      'id': widget.project?['id'] ?? widget.workspace.newId(),
      'name': name.trim(),
      'color': color.replaceAll('#', '').toUpperCase(),
      'icon': icon,
    });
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
                    builder: (buttonContext) => LabeledIconButton(
                      label: 'Choose project icon',
                      icon: Icon(
                        projectIcon(icon),
                        color: Color(parseHex(color) ?? 0xffa3be8c),
                      ),
                      onPressed: () async {
                        final selected = await pickProjectIcon(
                          buttonContext,
                          Color(parseHex(color) ?? 0xffa3be8c),
                        );
                        if (selected != null && mounted)
                          setState(() => icon = selected);
                      },
                    ),
                  ),
                ],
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
