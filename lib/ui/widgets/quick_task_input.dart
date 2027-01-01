import 'package:flutter/material.dart';

import '../../state/workspace.dart';
import 'command_input.dart';

class QuickTaskInput extends StatefulWidget {
  final WorkspaceController workspace;
  final int requestId;
  QuickTaskInput({super.key, required this.workspace})
    : requestId = workspace.quickAddRequest;

  @override
  State<QuickTaskInput> createState() => _QuickTaskInputState();
}

class _QuickTaskInputState extends State<QuickTaskInput> {
  final focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      snap();
      Future<void>.delayed(const Duration(milliseconds: 280), snap);
    });
  }

  void snap() {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      alignment: widget.workspace.quickAdd?.atTop == true ? 0 : 1,
    );
  }

  @override
  void didUpdateWidget(covariant QuickTaskInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.requestId != widget.requestId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        focus.requestFocus();
        snap();
      });
    }
  }

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.workspace;
    final request = w.quickAdd;
    if (request == null) return const SizedBox.shrink();
    final selected = w.selected;
    final section = request.section;
    return CommandInput(
      workspace: w,
      projectId: selected.startsWith('project:') ? selected.substring(8) : null,
      section: w.group == 'None' && section != 'Tasks' ? section : null,
      milestoneId: selected.startsWith('milestone:')
          ? selected.substring(10)
          : null,
      priorityId: w.group == 'Priority'
          ? w.priorities.where((p) => p.name == section).firstOrNull?.id
          : selected.startsWith('priority:')
          ? selected.substring(9)
          : null,
      scheduled: w.group == 'Date' ? DateTime.tryParse(section) : null,
      atTop: request.atTop,
      autofocus: true,
      focusNode: focus,
      onAdded: w.closeQuickTask,
    );
  }
}
