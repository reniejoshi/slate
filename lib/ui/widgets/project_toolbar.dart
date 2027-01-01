import 'package:flutter/material.dart';

import '../../state/workspace.dart';
import '../views/preferences.dart';
import '../../models/theme.dart';
import 'project_search.dart';
import 'project_icons.dart';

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
      'compactRows': workspace.compactRows,
    });
    if (workspace.selected == 'project:$project')
      workspace.selectProjectView(id);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    final project = workspace.projects.firstWhere(
      (p) => p['id'] == workspace.selected.substring(8),
    );
    final projectColor = Color(
      0xff000000 |
          (int.tryParse(
                (project['color'] as String? ?? '').replaceFirst('#', ''),
                radix: 16,
              ) ??
              0xa3be8c),
    );
    final views = workspace.views.where(
      (v) => v['projectId'] == workspace.selected.substring(8),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
          child: Row(
            children: [
              Icon(
                projectIcon(project['icon'] as String?),
                size: 18,
                color: projectColor,
              ),
              const SizedBox(width: 8),
              Text(
                project['name'] as String,
                style: TextStyle(
                  color: colors['text'],
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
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
      margin: const EdgeInsets.only(right: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: selected ? colors['accent'] : Colors.transparent,
            width: 2,
          ),
        ),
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
