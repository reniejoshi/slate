import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/repository.dart';
import 'package:planner/state/workspace.dart';

void main() {
  test('quick add leaves ungrouped tasks without a section', () async {
    final database = PlannerDatabase.memory();
    final workspace = WorkspaceController(PlannerRepository(database));
    await workspace.load();
    final priority = workspace.priorities.first;
    workspace.navigate('priority:${priority.id}');
    workspace.openQuickTask(atTop: false);
    expect(workspace.quickAdd!.section, isEmpty);
    await workspace.addTask('Read notes', priorityId: priority.id);
    expect(workspace.sectionFor(workspace.tasks.single), isEmpty);

    await workspace.addEntity('project', {'id': 'project', 'name': 'Study'});
    expect(workspace.projectSections('project'), isEmpty);
    await workspace.addTask('Review', projectId: 'project');
    expect(workspace.projectSections('project'), ['']);
    await database.close();
  });
}
