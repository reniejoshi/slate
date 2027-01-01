import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'command_input.dart';

class ProjectTaskCapture extends StatefulWidget {
  final WorkspaceController workspace;
  const ProjectTaskCapture({super.key, required this.workspace});

  @override
  State<ProjectTaskCapture> createState() => _ProjectTaskCaptureState();
}

class _ProjectTaskCaptureState extends State<ProjectTaskCapture> {
  bool editing = false;

  @override
  Widget build(BuildContext context) {
    final workspace = widget.workspace;
    final id = workspace.selected.substring(8);
    if (editing) {
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              setState(() => editing = false),
        },
        child: Focus(
          child: CommandInput(
            workspace: workspace,
            projectId: id,
            autofocus: true,
            onAdded: () => setState(() => editing = false),
          ),
        ),
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: () => setState(() => editing = true),
        style: TextButton.styleFrom(foregroundColor: context.slate['muted']),
        child: Text('+ Add task to ${workspace.projectName(id)}...'),
      ),
    );
  }
}
