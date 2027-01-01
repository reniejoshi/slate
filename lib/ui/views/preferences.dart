import '../widgets/labeled_icon_button.dart';

import 'package:flutter/material.dart';

import '../../models/theme.dart';
import '../../models/task.dart';
import '../../state/workspace.dart';
import '../../data/todoist_sync.dart';
import '../widgets/terminal_pane.dart';
import '../widgets/hex_color_field.dart';
import '../widgets/markdown_shortcuts.dart';

Future<String?> askText(
  BuildContext context,
  String title, {
  String initial = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _TextPrompt(title: title, initial: initial),
  );
}

class _TextPrompt extends StatefulWidget {
  final String title, initial;
  const _TextPrompt({required this.title, required this.initial});

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  late final TextEditingController controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: MarkdownShortcuts(
      controller: controller,
      child: TextField(
        controller: controller,
        autofocus: true,
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, controller.text.trim()),
        child: const Text('Save'),
      ),
    ],
  );
}

Future<int?> askColor(BuildContext context, int initial) =>
    pickHexColor(context, initial);

class PreferencesView extends StatelessWidget {
  final WorkspaceController workspace;
  final ScrollController? scrollController;
  const PreferencesView({
    super.key,
    required this.workspace,
    this.scrollController,
  });
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: scrollController,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Preferences', style: TextStyle(fontSize: 34)),
          const SizedBox(height: 24),
          TerminalPane(
            title: 'APPEARANCE',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final preset in palettes.entries)
                      TerminalButton(
                        preset.key,
                        onPressed: () {
                          workspace.colors = Map.of(preset.value);
                          workspace.saveSettings();
                        },
                      ),
                  ],
                ),
                for (final key in defaultColors.keys)
                  ListTile(
                    dense: true,
                    title: Text(key),
                    trailing: Builder(
                      builder: (buttonContext) => TextButton(
                        onPressed: () async {
                          final color = await askColor(
                            buttonContext,
                            workspace.colors[key]!,
                          );
                          if (color != null) {
                            workspace.colors[key] = color;
                            await workspace.saveSettings();
                          }
                        },
                        child: Text(
                          '#${workspace.colors[key]!.toRadixString(16).substring(2).toUpperCase()}',
                        ),
                      ),
                    ),
                  ),
                TerminalButton(
                  'Reset to default',
                  onPressed: () {
                    workspace.colors = Map.of(defaultColors);
                    workspace.saveSettings();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TerminalPane(
            title: 'PRIORITY SYSTEM',
            child: Column(
              children: [
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: workspace.priorities.length,
                  onReorderItem: (from, to) {
                    workspace.reorderPriority(from, to);
                  },
                  itemBuilder: (context, index) {
                    final p = workspace.priorities[index];
                    return ListTile(
                      key: ValueKey(p.id),
                      leading: ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_handle),
                      ),
                      title: Text('[!${p.name.toUpperCase()}]'),
                      trailing: Wrap(
                        children: [
                          Builder(
                            builder: (buttonContext) => LabeledIconButton(
                              label: 'Color',
                              icon: Icon(Icons.circle, color: Color(p.color)),
                              onPressed: () async {
                                final color = await askColor(
                                  buttonContext,
                                  p.color,
                                );
                                if (color != null) {
                                  await workspace.savePriority(
                                    Priority(p.id, p.name, color, p.rank),
                                  );
                                }
                              },
                            ),
                          ),
                          LabeledIconButton(
                            label: 'Rename',
                            icon: const Icon(Icons.edit),
                            onPressed: () async {
                              final name = await askText(
                                context,
                                'Priority name',
                                initial: p.name,
                              );
                              if (name != null && name.isNotEmpty) {
                                await workspace.savePriority(
                                  Priority(p.id, name, p.color, p.rank),
                                );
                              }
                            },
                          ),
                          LabeledIconButton(
                            label: 'Delete',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(context, p),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                TerminalButton(
                  '+ Add priority',
                  onPressed: () async {
                    final name = await askText(context, 'New priority');
                    if (name != null && name.isNotEmpty) {
                      await workspace.savePriority(
                        Priority(
                          workspace.newId(),
                          name,
                          0xffa3be8c,
                          workspace.priorities.length,
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TerminalPane(
            title: 'LABELS',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final label in workspace.labels)
                      InputChip(
                        label: Text('@$label'),
                        onDeleted: () {
                          workspace.labels.remove(label);
                          workspace.saveSettings();
                        },
                      ),
                  ],
                ),
                TerminalButton(
                  '+ Add label',
                  onPressed: () async {
                    final label = await askText(context, 'Label name');
                    if (label != null &&
                        label.isNotEmpty &&
                        !workspace.labels.contains(label)) {
                      workspace.labels.add(label);
                      await workspace.saveSettings();
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TerminalPane(
            title: 'TODOIST SYNC',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  initialValue: workspace.token,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Personal API token',
                  ),
                  onChanged: (v) => workspace.token = v.trim(),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    TerminalButton(
                      'Save token',
                      onPressed: workspace.saveSettings,
                    ),
                    TerminalButton(
                      'Sync now',
                      onPressed: () async {
                        await workspace.saveSettings();
                        try {
                          await TodoistSync(workspace).sync();
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Sync failed: $e')),
                            );
                          }
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, Priority p) async {
    final replacement = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('Delete ${p.name} · Reassign tasks'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'none'),
            child: const Text('No Priority'),
          ),
          for (final other in workspace.priorities.where((x) => x.id != p.id))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, other.id),
              child: Text(other.name),
            ),
        ],
      ),
    );
    if (replacement != null) {
      await workspace.removePriority(
        p,
        replacement == 'none' ? null : replacement,
      );
    }
  }
}
