import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';

class TaskDropZone extends StatelessWidget {
  final WorkspaceController workspace;
  final String? beforeId;
  final Map<String, dynamic> fields;
  const TaskDropZone({
    super.key,
    required this.workspace,
    this.beforeId,
    this.fields = const {},
  });

  @override
  Widget build(BuildContext context) => DragTarget<Task>(
    onAcceptWithDetails: (details) =>
        workspace.dropTask(details.data, beforeId: beforeId, fields: fields),
    builder: (context, candidates, rejected) {
      final active = candidates.any((task) => task?.id != beforeId);
      return AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: active ? 28 : 14,
        alignment: Alignment.center,
        color: active ? context.slate['highlight'] : Colors.transparent,
        child: active
            ? Text(
                'Drop here',
                style: TextStyle(color: context.slate['accent'], fontSize: 11),
              )
            : null,
      );
    },
  );
}
