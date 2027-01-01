import 'package:flutter/material.dart';

import '../../state/workspace.dart';
import 'hex_color_field.dart';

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
      if (activeView == null) 'layout': layout,
      if (activeView == null) 'group': group,
      if (activeView == null) 'sort': sort,
    };
    await widget.workspace.saveProject(project);
    if (activeView != null) {
      await widget.workspace.saveView({
        ...activeView!,
        'layout': layout,
        'group': group,
        'sort': sort,
      });
    }
    if (widget.workspace.selected == 'project:${project['id']}') {
      widget.workspace.configure(layout: layout, group: group, sort: sort);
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
                onChanged: (value) => color = colorHex(Color(value)),
              ),
              const SizedBox(height: 16),
              const Text('View settings'),
              for (final setting in [
                ('View type', layout, ['List', 'Table', 'Board']),
                ('Group by', group, ['None', 'Priority', 'Date', 'Section']),
                ('Sort by', sort, ['Manual', 'Priority', 'Title', 'Date']),
              ])
                DropdownButtonFormField<String>(
                  decoration: InputDecoration(labelText: setting.$1),
                  initialValue: setting.$2,
                  items: [
                    for (final value in setting.$3)
                      DropdownMenuItem(value: value, child: Text(value)),
                  ],
                  onChanged: (value) => setState(() {
                    if (setting.$1 == 'View type') layout = value!;
                    if (setting.$1 == 'Group by') group = value!;
                    if (setting.$1 == 'Sort by') sort = value!;
                  }),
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
