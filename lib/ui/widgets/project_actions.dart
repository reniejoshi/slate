import 'package:flutter/material.dart';

import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'hex_color_field.dart';
import 'labeled_icon_button.dart';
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
  final iconSearch = TextEditingController();

  @override
  void dispose() {
    iconSearch.dispose();
    super.dispose();
  }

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
    title: Text(widget.project == null ? 'Create project' : 'Edit project'),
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
                  MenuAnchor(
                    menuChildren: [
                      Container(
                        width: 292,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: context.slate['canvas'],
                          border: Border.all(color: context.slate['border']),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              controller: iconSearch,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                isDense: true,
                                prefixIcon: Icon(Icons.search, size: 16),
                                hintText: 'Search icons',
                                border: InputBorder.none,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 245,
                              child: GridView.count(
                                padding: EdgeInsets.zero,
                                crossAxisCount: 6,
                                mainAxisSpacing: 4,
                                crossAxisSpacing: 4,
                                childAspectRatio: 1.15,
                                children: [
                                  for (final entry
                                      in projectIcons.entries.where(
                                        (entry) => entry.key.contains(
                                          iconSearch.text.trim().toLowerCase(),
                                        ),
                                      ))
                                    Tooltip(
                                      message: entry.key,
                                      child: InkWell(
                                        onTap: () {
                                          setState(() {
                                            icon = entry.key;
                                            iconSearch.clear();
                                          });
                                          MenuController.maybeOf(context)
                                              ?.close();
                                        },
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: icon == entry.key
                                                ? context.slate['highlight']
                                                : null,
                                          ),
                                          child: Icon(
                                            entry.value,
                                            color: Color(
                                              parseHex(color) ?? 0xffa3be8c,
                                            ),
                                            size: 19,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    builder: (context, controller, _) => LabeledIconButton(
                      label: 'Choose project icon',
                      icon: Icon(
                        projectIcon(icon),
                        color: Color(parseHex(color) ?? 0xffa3be8c),
                      ),
                      onPressed: () => controller.isOpen
                          ? controller.close()
                          : controller.open(),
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
