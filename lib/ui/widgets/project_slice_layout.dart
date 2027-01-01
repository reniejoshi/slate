import 'package:flutter/material.dart';

import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'terminal_pane.dart';

class ProjectSliceLayout extends StatelessWidget {
  final WorkspaceController workspace;
  final Widget child;

  const ProjectSliceLayout({
    super.key,
    required this.workspace,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!workspace.selected.startsWith('project:') ||
        workspace.slice == 'None') {
      return child;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final panel = _SlicePanel(workspace: workspace);
        if (constraints.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [panel, const SizedBox(height: 16), child],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 190, child: panel),
            const SizedBox(width: 16),
            Expanded(child: child),
          ],
        );
      },
    );
  }
}

class _SlicePanel extends StatelessWidget {
  final WorkspaceController workspace;
  const _SlicePanel({required this.workspace});

  @override
  Widget build(BuildContext context) {
    final counts = workspace.sliceCounts;
    final keys = counts.keys.toList()
      ..sort((a, b) {
        if (a.isEmpty) return b.isEmpty ? 0 : 1;
        if (b.isEmpty) return -1;
        return workspace.sliceLabel(a).compareTo(workspace.sliceLabel(b));
      });
    return TerminalPane(
      title: 'Slices',
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MenuAnchor(
            menuChildren: [
              for (final field in WorkspaceController.sliceFields)
                MenuItemButton(
                  onPressed: () => workspace.setSlice(field),
                  child: Text(field == 'None' ? 'No slicing' : field),
                ),
            ],
            builder: (context, menu, _) => TextButton(
              onPressed: () => menu.isOpen ? menu.close() : menu.open(),
              child: Row(
                children: [
                  Expanded(child: Text(workspace.slice)),
                  const Icon(Icons.expand_more, size: 18),
                ],
              ),
            ),
          ),
          _SliceOption(
            label: 'All',
            count: workspace.unslicedVisible.length,
            selected: workspace.sliceValue == null,
            onTap: () => workspace.selectSlice(null),
          ),
          for (final key in keys)
            _SliceOption(
              label: workspace.sliceLabel(key),
              count: counts[key]!,
              selected: workspace.sliceValue == key,
              onTap: () => workspace.selectSlice(key),
            ),
        ],
      ),
    );
  }
}

class _SliceOption extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _SliceOption({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          color: selected ? colors['highlight'] : null,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? colors['accent'] : colors['text'],
                  ),
                ),
              ),
              Text(
                '$count',
                style: TextStyle(color: colors['muted'], fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
