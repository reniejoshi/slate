import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/repository.dart';
import 'package:planner/state/workspace.dart';
import 'package:planner/models/task.dart';

void main() {
  test('workspace persists task edits and priority assignments', () async {
    final database = PlannerDatabase.memory();
    final repository = PlannerRepository(database);
    final workspace = WorkspaceController(repository);
    await workspace.load();
    expect(workspace.priorities.length, 5);
    final priority = workspace.priorities.first;
    await workspace.addTask('Write notes', priorityId: priority.id);
    await workspace.edit(workspace.tasks.single, {
      'scheduled': DateTime.now().toIso8601String(),
    });
    expect(workspace.visible, isEmpty);
    workspace.navigate('Today');
    expect(workspace.visible.single.title, 'Write notes');
    await workspace.shutdownDay();
    workspace.navigate('Inbox');
    expect(workspace.visible.single.priorityId, priority.id);
    final reloaded = WorkspaceController(repository);
    await reloaded.load();
    expect(reloaded.tasks.single.scheduled, isNull);
    expect(Task.fromJson(reloaded.tasks.single.toJson()).title, 'Write notes');
    await database.close();
  });
}
