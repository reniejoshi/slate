import 'package:flutter/material.dart';

import '../../state/workspace.dart';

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
  late final fields = Map<String, String>.from(
    widget.project?['fields'] as Map? ?? {},
  );
  final form = GlobalKey<FormState>();
  String newField = '';

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    final project = <String, dynamic>{
      ...?widget.project,
      'id': widget.project?['id'] ?? widget.workspace.newId(),
      'name': name.trim(),
      'color': color.replaceAll('#', '').toUpperCase(),
      'fields': fields,
    };
    await widget.workspace.saveProject(project);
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
              TextFormField(
                initialValue: color,
                decoration: const InputDecoration(labelText: 'Color hex'),
                validator: (value) =>
                    RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(value?.trim() ?? '')
                    ? null
                    : 'Enter six hex digits',
                onSaved: (value) => color = value!.trim(),
              ),
              const SizedBox(height: 16),
              const Text('Fields'),
              for (final key in fields.keys.toList())
                Row(
                  key: ValueKey(key),
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: fields[key],
                        decoration: InputDecoration(labelText: key),
                        onChanged: (value) => fields[key] = value,
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => fields.remove(key)),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey('new-field'),
                      decoration: const InputDecoration(
                        labelText: 'New field name',
                      ),
                      onChanged: (value) => newField = value.trim(),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      if (newField.isNotEmpty &&
                          !fields.containsKey(newField)) {
                        setState(() {
                          fields[newField] = '';
                          newField = '';
                        });
                      }
                    },
                    icon: const Icon(Icons.add),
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
