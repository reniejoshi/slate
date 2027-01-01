import 'package:flutter/material.dart';

import '../../models/theme.dart';
import '../../state/workspace.dart';

class ProjectViewSettings extends StatelessWidget {
  final WorkspaceController workspace;
  const ProjectViewSettings({super.key, required this.workspace});

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      for (final setting in [
        ('layout', 'View type', workspace.layout, ['List', 'Table', 'Board']),
        (
          'group',
          'Group by',
          workspace.group,
          ['None', 'Priority', 'Date', 'Section', 'Label', 'Milestone'],
        ),
        (
          'sort',
          'Sort by',
          workspace.sort,
          ['Manual', 'Priority', 'Title', 'Date'],
        ),
        ('slice', 'Slice by', workspace.slice, WorkspaceController.sliceFields),
      ])
        SubmenuButton(
          menuChildren: [
            for (final value in setting.$4)
              MenuItemButton(
                onPressed: () => workspace.setViewSetting(setting.$1, value),
                leadingIcon: value == setting.$3
                    ? const Icon(Icons.check, size: 16)
                    : const SizedBox(width: 16),
                child: Text(value),
              ),
          ],
          child: Text(setting.$2 + '  ·  ' + setting.$3),
        ),
      if (workspace.layout == 'List')
        MenuItemButton(
          onPressed: () => workspace.setCompactRows(!workspace.compactRows),
          leadingIcon: Icon(
            workspace.compactRows
                ? Icons.check_box
                : Icons.check_box_outline_blank,
            size: 16,
          ),
          child: const Text('Compact rows'),
        ),
    ],
    builder: (context, menu, _) => Semantics(
      label: 'View settings',
      button: true,
      child: OutlinedButton.icon(
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        icon: const Icon(Icons.settings_outlined, size: 16),
        label: const Text('View'),
        style: OutlinedButton.styleFrom(
          foregroundColor: context.slate['text'],
          side: BorderSide(color: context.slate['border']),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
      ),
    ),
  );
}
