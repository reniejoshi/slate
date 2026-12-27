import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/ui/views/preferences.dart';

void main() {
  testWidgets('text prompt remains valid during the closing transition', (
    tester,
  ) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await askText(
                  context,
                  'Task title',
                  initial: 'Original',
                );
              },
              child: const Text('Open prompt'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open prompt'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Updated');
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(result, 'Updated');
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open prompt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
