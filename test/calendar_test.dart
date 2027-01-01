import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/repository.dart';
import 'package:planner/main.dart';
import 'package:planner/state/workspace.dart';

void main() {
  testWidgets('calendar keeps overdue compact and paints a timed task', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = PlannerDatabase.memory();
    final repository = PlannerRepository(database);
    final workspace = WorkspaceController(repository);
    await tester.runAsync(() async {
      await workspace.load();
      await workspace.addTask('Unscheduled sample');
      await workspace.addTask(
        'Overdue sample',
        scheduled: DateTime.now().subtract(const Duration(days: 1)),
      );
      workspace.navigate('Calendar');
    });

    await tester.pumpWidget(SlateApp(workspace: workspace));
    await tester.pumpAndSettle();

    expect(find.text('OVERDUE · 1'), findsOneWidget);
    expect(find.text('Overdue sample'), findsNothing);
    expect(find.text('Unscheduled sample'), findsOneWidget);
    expect(find.text('07:00').hitTestable(), findsOneWidget);

    await tester.tap(find.text('OVERDUE · 1'));
    await tester.pumpAndSettle();
    expect(find.text('Overdue sample'), findsOneWidget);

    final nineLabel = find.text('09:00').hitTestable();
    expect(nineLabel, findsOneWidget);
    final start = tester.getCenter(nineLabel) + const Offset(100, 0);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(0, 80));
    await tester.pump();
    expect(find.text('75m'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();

    final input = find.byType(TextField).last;
    await tester.enterText(input, 'Painted event');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      workspace.tasks
          .where((task) => task.title == 'Painted event')
          .single
          .blockMinutes,
      75,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(database.close);
  });
}
