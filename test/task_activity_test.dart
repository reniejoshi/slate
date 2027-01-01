import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/repository.dart';
import 'package:planner/models/task_activity.dart';
import 'package:planner/state/workspace.dart';

void main() {
  test(
    'task activity survives reload and records completion and undo',
    () async {
      final database = PlannerDatabase.memory();
      final repository = PlannerRepository(database);
      final workspace = WorkspaceController(repository);
      await workspace.load();
      await workspace.addTask('Write notes');
      await workspace.edit(workspace.tasks.single, {'done': true});
      expect(
        workspace.activity.map((entry) => entry.type),
        containsAll([TaskActivityType.added, TaskActivityType.completed]),
      );

      await workspace.undo();
      final reloaded = WorkspaceController(repository);
      await reloaded.load();
      expect(reloaded.tasks.single.done, isFalse);
      expect(
        reloaded.activity.map((entry) => entry.type),
        contains(TaskActivityType.reopened),
      );

      await reloaded.deleteTask(reloaded.tasks.single);
      expect(
        reloaded.activity.map((entry) => entry.type),
        contains(TaskActivityType.deleted),
      );
      await database.close();
    },
  );
}
