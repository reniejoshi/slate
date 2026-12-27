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
              w.configure(layout: 'List', group: 'None', sort: 'Priority');
            }),
          ),
          for (final v in views)
            ChoiceChip(
              label: Text(v['name'] as String),
              selected: active == v['id'],
              onSelected: (_) => setState(() {
                active = v['id'] as String;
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
          for (final layout in ['List', 'Table', 'Board'])
            ChoiceChip(
              label: Text(layout),
              selected: w.layout == layout,
              onSelected: (_) => w.configure(layout: layout),
            ),
          for (final field in ['group', 'sort'])
            DropdownButton<String>(
              value: field == 'group' ? w.group : w.sort,
              items: [
                for (final value
                    in field == 'group'
                        ? ['None', 'Priority', 'Date', 'Section']
                        : ['Priority', 'Title', 'Date'])
                  DropdownMenuItem(value: value, child: Text('$field: $value')),
              ],
              onChanged: (v) {
                if (field == 'group') {
                  w.configure(group: v);
                } else {
                  w.configure(sort: v);
                }
              },
            ),
        ],
      ),
    );
  }
}
