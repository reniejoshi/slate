import 'package:flutter/material.dart';

import '../../state/workspace.dart';
import '../views/preferences.dart';

class ProjectToolbar extends StatelessWidget {
  final WorkspaceController workspace;
  const ProjectToolbar({super.key, required this.workspace});

  void selectDefault() {
    workspace.selectProjectView(null);
  }

  void selectView(Map<String, dynamic> view) {
    workspace.selectProjectView(view['id'] as String);
  }

  Future<void> manageView(
    BuildContext context,
    Map<String, dynamic> view,
    String action,
  ) async {
    if (action == 'rename') {
      final name = await askText(
        context,
        'Rename view',
        initial: view['name'] as String,
      );
      if (name != null && name.isNotEmpty) {
        await workspace.saveView({...view, 'name': name});
      }
    } else if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete view?'),
          content: Text(view['name'] as String),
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
      if (confirmed == true) await workspace.deleteView(view['id'] as String);
    }
  }

  Future<void> createView(BuildContext context) async {
    final project = workspace.selected.substring(8);
    final name = await askText(context, 'Save view name');
    if (name == null || name.isEmpty) return;
    await workspace.addEntity('view', {
      'name': name,
      'projectId': project,
      'layout': workspace.layout,
      'group': workspace.group,
      'sort': workspace.sort,
      'slice': workspace.slice,
    });
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        ChoiceChip(
          label: const Text('Default'),
          selected: workspace.activeViewId == null,
          onSelected: (_) => selectDefault(),
        ),
        for (final view in workspace.views.where(
          (v) => v['projectId'] == workspace.selected.substring(8),
        ))
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChoiceChip(
                label: Text(view['name'] as String),
                selected: workspace.activeViewId == view['id'],
                onSelected: (_) => selectView(view),
              ),
              PopupMenuButton<String>(
                tooltip: 'View actions',
                onSelected: (action) => manageView(context, view, action),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
                icon: const Icon(Icons.more_vert, size: 18),
              ),
            ],
          ),
        IconButton(
          tooltip: 'Save view',
          onPressed: () => createView(context),
          icon: const Icon(Icons.add),
        ),
      ],
    ),
  );
}
