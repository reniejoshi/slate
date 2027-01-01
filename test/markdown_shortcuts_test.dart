import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/ui/widgets/markdown_shortcuts.dart';
import 'package:planner/ui/widgets/markdown_title.dart';
import 'package:planner/models/theme.dart';

void main() {
  testWidgets('format shortcuts edit the selected text', (tester) async {
    final controller = TextEditingController(text: 'hello');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdownShortcuts(
            controller: controller,
            child: TextField(controller: controller),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(controller.text, '[hello](url)');
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Markdown title renders formatted text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [SlateColors(defaultColors)]),
        home: const Scaffold(
          body: MarkdownTitle(
            '**bold** *italic* <u>underlined</u> ~~removed~~ [link](https://example.com)',
            style: TextStyle(),
          ),
        ),
      ),
    );
    final text = tester.widget<Text>(find.byType(Text));
    final rendered = text.textSpan!.toPlainText();
    expect(rendered, 'bold italic underlined removed link');
  });
}
