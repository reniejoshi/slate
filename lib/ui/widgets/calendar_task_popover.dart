import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'task_inline_editor.dart';

class CalendarTaskPopover extends StatefulWidget {
  final Task task;
  final WorkspaceController workspace;
  final Widget Function(VoidCallback open) builder;

  const CalendarTaskPopover({
    super.key,
    required this.task,
    required this.workspace,
    required this.builder,
  });

  @override
  State<CalendarTaskPopover> createState() => _CalendarTaskPopoverState();
}

class _CalendarTaskPopoverState extends State<CalendarTaskPopover> {
  final portal = OverlayPortalController();
  final link = LayerLink();
  final target = GlobalKey();
  bool above = false;
  bool alignRight = false;
  double width = 380;
  double maxHeight = 440;

  @override
  void initState() {
    super.initState();
    widget.workspace.addListener(workspaceChanged);
  }

  @override
  void didUpdateWidget(covariant CalendarTaskPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspace != widget.workspace) {
      oldWidget.workspace.removeListener(workspaceChanged);
      widget.workspace.addListener(workspaceChanged);
    }
  }

  @override
  void dispose() {
    widget.workspace.removeListener(workspaceChanged);
    super.dispose();
  }

  void workspaceChanged() {
    if (!portal.isShowing || widget.workspace.editingTaskId == widget.task.id)
      return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          portal.isShowing &&
          widget.workspace.editingTaskId != widget.task.id) {
        portal.hide();
      }
    });
  }

  void open() {
    final box = target.currentContext?.findRenderObject();
    final screen = MediaQuery.sizeOf(context);
    final origin = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero)
        : Offset.zero;
    final size = box is RenderBox && box.hasSize ? box.size : Size.zero;
    final below = screen.height - origin.dy - size.height;
    setState(() {
      width = math.min(380, math.max(1, screen.width - 24)).toDouble();
      above = below < 280 && origin.dy > below;
      alignRight = origin.dx + width > screen.width - 12;
      maxHeight = math
          .min(440, math.max(100, (above ? origin.dy : below) - 12))
          .toDouble();
    });
    widget.workspace.beginTaskEdit(widget.task.id);
    portal.show();
  }

  void close() {
    portal.hide();
    widget.workspace.endTaskEdit(widget.task.id);
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: portal,
    overlayChildBuilder: (context) => Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: close,
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          child: CompositedTransformFollower(
            link: link,
            showWhenUnlinked: false,
            targetAnchor: above
                ? (alignRight ? Alignment.topRight : Alignment.topLeft)
                : (alignRight ? Alignment.bottomRight : Alignment.bottomLeft),
            followerAnchor: above
                ? (alignRight ? Alignment.bottomRight : Alignment.bottomLeft)
                : (alignRight ? Alignment.topRight : Alignment.topLeft),
            offset: Offset(0, above ? -4 : 4),
            child: SizedBox(
              width: width,
              child: Material(
                color: context.slate['surface'],
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  child: SingleChildScrollView(
                    child: TaskInlineEditor(
                      key: ValueKey(widget.task.id),
                      task: widget.task,
                      workspace: widget.workspace,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
    child: CompositedTransformTarget(
      key: target,
      link: link,
      child: widget.builder(open),
    ),
  );
}
