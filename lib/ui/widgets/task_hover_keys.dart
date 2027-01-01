import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/task.dart';

class TaskHoverKeys extends StatefulWidget {
  final Task task;
  final void Function(Task, String) action;
  final Widget child;
  final ValueChanged<bool>? onHoverChanged;
  const TaskHoverKeys({
    super.key,
    required this.task,
    required this.action,
    required this.child,
    this.onHoverChanged,
  });
  @override
  State<TaskHoverKeys> createState() => _TaskHoverKeysState();
}

class _TaskHoverKeysState extends State<TaskHoverKeys> {
  bool hovering = false;
  bool handle(KeyEvent event) {
    if (!hovering ||
        event is! KeyDownEvent ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return false;
    }
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus != null &&
        (focus.widget is EditableText ||
            focus.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return false;
    }
    final key = event.logicalKey.keyLabel.toUpperCase();
    if (HardwareKeyboard.instance.isShiftPressed && key != 'D') return false;
    if (!['P', 'L', 'D', 'T'].contains(key)) return false;
    widget.action(
      widget.task,
      key == 'D' && HardwareKeyboard.instance.isShiftPressed ? 'deadline' : key,
    );
    return true;
  }

  void enter(PointerEnterEvent event) {
    if (!hovering) {
      hovering = true;
      widget.onHoverChanged?.call(true);
      HardwareKeyboard.instance.addHandler(handle);
    }
  }

  void exit(PointerExitEvent event) {
    hovering = false;
    widget.onHoverChanged?.call(false);
    HardwareKeyboard.instance.removeHandler(handle);
  }

  @override
  void dispose() {
    if (hovering) {
      HardwareKeyboard.instance.removeHandler(handle);
      widget.onHoverChanged?.call(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      MouseRegion(onEnter: enter, onExit: exit, child: widget.child);
}
