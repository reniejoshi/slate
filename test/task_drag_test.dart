import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/repository.dart';
import 'package:planner/main.dart';
import 'package:planner/state/workspace.dart';
import 'package:planner/ui/widgets/task_drop_zone.dart';

void main() {
  testWidgets('dragging a task before another persists its order', (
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
      await workspace.addEntity('project', {'name': 'Work'});
      final project = workspace.projects.single['id'] as String;
      await workspace.addTask('First', projectId: project);
      await workspace.addTask('Second', projectId: project);
      workspace.navigate('project:$project');
    });
    await tester.pumpWidget(SlateApp(workspace: workspace));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Second')),
    );
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.byType(TaskDropZone).first));
    await tester.pump();
    expect(find.text('Drop here'), findsOneWidget);
    await gesture.up();
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    final reloaded = WorkspaceController(repository);
    await tester.runAsync(() async {
      await reloaded.load();
      reloaded.navigate('project:${workspace.projects.single['id']}');
    });
    expect(reloaded.visible.map((t) => t.title), ['Second', 'First']);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(database.close);
  });
}
