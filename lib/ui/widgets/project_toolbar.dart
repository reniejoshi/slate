import 'package:flutter/material.dart';

import '../../state/workspace.dart';
import '../views/preferences.dart';
import '../../models/theme.dart';
import 'project_search.dart';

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
    final id = workspace.newId();
    await workspace.addEntity('view', {
      'id': id,
      'name': name,
      'projectId': project,
      'layout': workspace.layout,
      'group': workspace.group,
      'sort': workspace.sort,
      'slice': workspace.slice,
      'query': workspace.viewQuery,
    });
    if (workspace.selected == 'project:$project')
      workspace.selectProjectView(id);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    final views = workspace.views.where(
      (v) => v['projectId'] == workspace.selected.substring(8),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _ViewTab(
                label: 'Default',
                selected: workspace.activeViewId == null,
                onTap: selectDefault,
              ),
              for (final view in views)
                _ViewTab(
                  label: view['name'] as String,
                  selected: workspace.activeViewId == view['id'],
                  onTap: () => selectView(view),
                  onAction: (action) => manageView(context, view, action),
                ),
              TextButton.icon(
                onPressed: () => createView(context),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('New view'),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colors['border']),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ProjectSearch(workspace: workspace),
        ),
      ],
    );
  }
}

class _ViewTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<String>? onAction;

  const _ViewTab({
    required this.label,
    required this.selected,
    required this.onTap,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    return Container(
      margin: const EdgeInsets.only(top: 8, right: 2),
      decoration: BoxDecoration(
        color: selected ? colors['surface'] : null,
        border: selected ? Border.all(color: colors['border']) : null,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.view_list_outlined,
                    size: 16,
                    color: colors[selected ? 'text' : 'muted'],
                  ),
                  const SizedBox(width: 7),
                  Text(
                    label,
                    style: TextStyle(
                      color: colors[selected ? 'text' : 'muted'],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (selected && onAction != null)
            MenuAnchor(
              menuChildren: [
                MenuItemButton(
                  onPressed: () => onAction!('rename'),
                  child: const Text('Rename'),
                ),
                MenuItemButton(
                  onPressed: () => onAction!('delete'),
                  child: const Text('Delete'),
                ),
              ],
              builder: (context, menu, _) => InkWell(
                onTap: () => menu.isOpen ? menu.close() : menu.open(),
                child: const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.expand_more, size: 16),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
