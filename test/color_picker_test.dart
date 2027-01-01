import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/ui/widgets/hex_color_field.dart';

void main() {
  testWidgets('color picker stays usable with semantics during dragging', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    int? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await pickHexColor(context, 0xffa3be8c),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final sliders = find.byType(Slider);
    expect(sliders, findsNWidgets(3));
    final gesture = await tester.startGesture(tester.getCenter(sliders.first));
    await gesture.moveBy(const Offset(30, -20));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    expect(tester.widget<TextField>(field).controller!.text, isNotEmpty);
    await tester.enterText(field, 'FF0000');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(result, 0xffff0000);
    semantics.dispose();
  });
}
