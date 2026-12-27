import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/repository.dart';
import 'package:planner/main.dart';
import 'package:planner/models/task.dart';
import 'package:planner/state/workspace.dart';

void main() {
  testWidgets('desktop navigation renders the daily workspace', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final database = PlannerDatabase.memory();
    final workspace = WorkspaceController(PlannerRepository(database));
    workspace.tasks.add(
      Task(
        id: 'one',
        title: 'Review notes',
        scheduled: DateTime.now(),
        updated: DateTime.now(),
      ),
    );
    await tester.pumpWidget(SlateApp(workspace: workspace));
    await tester.tap(find.text('Today'));
    await tester.pump();
    expect(find.text('Review notes'), findsOneWidget);
    expect(find.text('DAILY TIMEBAR'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });
}
