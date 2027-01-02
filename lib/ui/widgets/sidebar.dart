import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'labeled_icon_button.dart';
import 'project_icons.dart';

class WorkspaceSidebar extends StatefulWidget {
  final WorkspaceController workspace;
  final VoidCallback addProject;
  final void Function(Map<String, dynamic>) editProject;
  const WorkspaceSidebar({
    super.key,
    required this.workspace,
    required this.addProject,
    required this.editProject,
  });
  @override
  State<WorkspaceSidebar> createState() => _WorkspaceSidebarState();
}

class _WorkspaceSidebarState extends State<WorkspaceSidebar> {
  bool projectsExpanded = true;
  bool prioritiesExpanded = true;

  @override
  Widget build(BuildContext context) {
    final workspace = widget.workspace;
    final c = context.slate;
    return Container(
      width: 224,
      color: c['surface'],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 22, 12, 20),
            child: Row(
              children: [
                Text('▣', style: TextStyle(color: c['accent'], fontSize: 27)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SLATE',
                        style: TextStyle(
                          color: c['text'],
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                      ),
                      Text(
                        'TASK WORKSPACE',
                        style: TextStyle(
                          color: c['muted'],
                          fontSize: 9,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                LabeledIconButton(
                  label: 'Toggle sidebar',
                  onPressed: workspace.toggleSidebar,
                  icon: Icon(
                    Icons.view_sidebar_outlined,
                    size: 18,
                    color: c['muted'],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
              children: [
                _Heading('WORKSPACE'),
                for (final entry in const [
                  ('Inbox', '▣'),
                  ('Today', '◷'),
                  ('Calendar', '▦'),
                  ('Milestones', '◇'),
                  ('Log', '≡'),
                ])
                  _NavItem(
                    workspace: workspace,
                    id: entry.$1,
                    icon: entry.$2,
                    label: entry.$1,
                  ),
                _Heading(
                  'PROJECTS',
                  onAdd: widget.addProject,
                  expanded: projectsExpanded,
                  onToggle: () =>
                      setState(() => projectsExpanded = !projectsExpanded),
                ),
                if (projectsExpanded)
                  for (final p in workspace.projects)
                    _NavItem(
                      workspace: workspace,
                      id: 'project:${p['id']}',
                      icon: '#',
                      projectIconName: p['icon'] as String? ?? 'folder',
                      label: p['name'] as String,
                      color: Color(
                        0xff000000 |
                            (int.tryParse(
                                  p['color'] as String? ?? '',
                                  radix: 16,
                                ) ??
                                0xa3be8c),
                      ),
                      onActions: () => widget.editProject(p),
                    ),
                if (projectsExpanded && workspace.projects.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 20, bottom: 8),
                    child: InkWell(
                      onTap: widget.addProject,
                      child: Text(
                        '+ Create project',
                        style: TextStyle(color: c['muted'], fontSize: 11),
                      ),
                    ),
                  ),
                _Heading(
                  'PRIORITY VIEWS',
                  expanded: prioritiesExpanded,
                  onToggle: () =>
                      setState(() => prioritiesExpanded = !prioritiesExpanded),
                ),
                if (prioritiesExpanded)
                  for (final p in workspace.priorities)
                    _NavItem(
                      workspace: workspace,
                      id: 'priority:${p.id}',
                      icon: '●',
                      label: p.name,
                      color: Color(p.color),
                      count: workspace.tasks
                          .where((t) => !t.done && t.priorityId == p.id)
                          .length,
                    ),
              ],
            ),
          ),
          Container(height: 1, color: c['border']),
          _NavItem(
            workspace: workspace,
            id: 'Preferences',
            icon: '⚙',
            label: 'Preferences',
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  final VoidCallback? onAdd;
  final bool? expanded;
  final VoidCallback? onToggle;
  const _Heading(this.text, {this.onAdd, this.expanded, this.onToggle});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 12, 5),
    child: Row(
      children: [
        if (onToggle != null)
          InkWell(
            onTap: onToggle,
            child: Icon(
              expanded == true ? Icons.expand_more : Icons.chevron_right,
              size: 15,
              color: context.slate['muted'],
            ),
          ),
        Expanded(
          child: InkWell(
            onTap: onToggle,
            child: Text(
              text,
              style: TextStyle(
                color: context.slate['muted'],
                fontSize: 10,
                letterSpacing: 1.3,
              ),
            ),
          ),
        ),
        if (onAdd != null) InkWell(onTap: onAdd, child: const Text('+')),
      ],
    ),
  );
}

class _NavItem extends StatefulWidget {
  final WorkspaceController workspace;
  final String id, icon, label;
  final Color? color;
  final String? projectIconName;
  final VoidCallback? onActions;
  final int? count;
  const _NavItem({
    required this.workspace,
    required this.id,
    required this.icon,
    required this.label,
    this.color,
    this.projectIconName,
    this.onActions,
    this.count,
  });
  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool hovering = false;

  @override
  Widget build(BuildContext context) {
    final workspace = widget.workspace;
    final id = widget.id;
    final icon = widget.icon;
    final label = widget.label;
    final color = widget.color;
    final projectIconName = widget.projectIconName;
    final onActions = widget.onActions;
    final c = context.slate;
    final active = workspace.selected == id;
    return DragTarget<Task>(
      onAcceptWithDetails: (d) {
        final t = d.data;
        if (id == 'Inbox') {
          workspace.edit(t, {'scheduled': null, 'projectId': null});
        }
        if (id == 'Today') {
          workspace.edit(t, {'scheduled': DateTime.now().toIso8601String()});
        }
        if (id.startsWith('project:')) {
          workspace.edit(t, {'projectId': id.substring(8)});
        }
        if (id.startsWith('priority:')) {
          workspace.edit(t, {'priorityId': id.substring(9)});
        }
      },
      builder: (context, _, _) => MouseRegion(
        onEnter: (_) => setState(() => hovering = true),
        onExit: (_) => setState(() => hovering = false),
        child: InkWell(
          onTap: () => workspace.navigate(id),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(color: active ? c['highlight'] : null),
            child: Row(
              children: [
                Container(
                  width: 2,
                  height: 20,
                  margin: const EdgeInsets.only(right: 7),
                  color: active ? c['accent'] : Colors.transparent,
                ),
                SizedBox(
                  width: 25,
                  child: projectIconName != null
                      ? Icon(
                          projectIcon(projectIconName),
                          size: 18,
                          color: color,
                        )
                      : Text(
                          icon,
                          style: TextStyle(
                            color: color ?? (active ? c['accent'] : c['muted']),
                            fontSize: 17,
                          ),
                        ),
                ),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? c['text'] : c['muted'],
                      fontSize: 13,
                    ),
                  ),
                ),
                if (widget.count != null && !hovering)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      '${widget.count}',
                      style: TextStyle(color: c['muted'], fontSize: 10),
                    ),
                  ),
                if (onActions != null && (hovering || active))
                  InkWell(
                    onTap: onActions,
                    child: const Icon(Icons.more_horiz, size: 18),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
