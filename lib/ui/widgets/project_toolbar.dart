import 'package:flutter/material.dart';

import '../../state/workspace.dart';
import '../views/preferences.dart';

class ProjectToolbar extends StatefulWidget {
  final WorkspaceController workspace;
  const ProjectToolbar({super.key, required this.workspace});
  @override
  State<ProjectToolbar> createState() => _ProjectToolbarState();
}

class _ProjectToolbarState extends State<ProjectToolbar> {
  String? active;
  @override
  Widget build(BuildContext context) {
    final w = widget.workspace;
    final project = w.selected.substring(8);
    final views = w.views.where((v) => v['projectId'] == project);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('Default'),
            selected: active == null,
            onSelected: (_) => setState(() {
              active = null;
              w.activeViewId = null;
              final settings = w.projects.firstWhere((p) => p['id'] == project);
              w.configure(
                layout: settings['layout'] as String? ?? 'List',
                group: settings['group'] as String? ?? 'None',
                sort: settings['sort'] as String? ?? 'Manual',
              );
            }),
          ),
          for (final v in views)
            ChoiceChip(
              label: Text(v['name'] as String),
              selected: active == v['id'],
              onSelected: (_) => setState(() {
                active = v['id'] as String;
                w.activeViewId = active;
                w.configure(
                  layout: v['layout'] as String,
                  group: v['group'] as String,
                  sort: v['sort'] as String,
                );
              }),
            ),
          IconButton(
            tooltip: 'Save view',
            icon: const Icon(Icons.add),
            onPressed: () async {
              final name = await askText(context, 'Save view name');
              if (name != null && name.isNotEmpty) {
                await w.addEntity('view', {
                  'name': name,
                  'projectId': project,
                  'layout': w.layout,
                  'group': w.group,
                  'sort': w.sort,
                });
              }
            },
          ),
        ],
      ),
    );
  }
}
