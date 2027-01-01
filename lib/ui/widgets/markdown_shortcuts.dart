import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class MarkdownShortcuts extends StatelessWidget {
  final TextEditingController controller;
  final Widget child;
  const MarkdownShortcuts({
    super.key,
    required this.controller,
    required this.child,
  });

  KeyEventResult handle(FocusNode node, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        (!keys.isControlPressed && !keys.isMetaPressed)) {
      return KeyEventResult.ignored;
    }
    final markers = <LogicalKeyboardKey, (String, String)>{
      LogicalKeyboardKey.keyB: ('**', '**'),
      LogicalKeyboardKey.keyI: ('*', '*'),
      LogicalKeyboardKey.keyU: ('<u>', '</u>'),
      LogicalKeyboardKey.keyE: ('`', '`'),
      LogicalKeyboardKey.keyK: ('[', '](url)'),
      if (keys.isShiftPressed) LogicalKeyboardKey.keyS: ('~~', '~~'),
    };
    final pair = markers[event.logicalKey];
    if (pair == null) return KeyEventResult.ignored;
    final value = controller.value;
    final selection = value.selection;
    if (!selection.isValid) return KeyEventResult.handled;
    final start = selection.start;
    final end = selection.end;
    final selected = value.text.substring(start, end);
    final replacement = '${pair.$1}$selected${pair.$2}';
    controller.value = TextEditingValue(
      text: value.text.replaceRange(start, end, replacement),
      selection: event.logicalKey == LogicalKeyboardKey.keyK
          ? TextSelection(
              baseOffset: start + selected.length + 3,
              extentOffset: start + selected.length + 6,
            )
          : TextSelection(
              baseOffset: start + pair.$1.length,
              extentOffset: start + pair.$1.length + selected.length,
            ),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(onKeyEvent: handle, child: child);
}
