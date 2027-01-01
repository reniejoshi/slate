import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:planner/data/database.dart';
import 'package:planner/data/repository.dart';
import 'package:planner/data/todoist_sync.dart';
import 'package:planner/models/task_capture.dart';
import 'package:planner/models/task.dart';
import 'package:planner/state/workspace.dart';

void main() {
  test('Todoist Inbox and task order survive a reload', () async {
    final database = PlannerDatabase.memory();
    final repository = PlannerRepository(database);
    final workspace = WorkspaceController(repository);
    await workspace.load();
    final client = MockClient(
      (request) async => http.Response(
        jsonEncode({
          'projects': [
            {'id': 'inbox', 'name': 'Inbox', 'is_inbox_project': true},
            {'id': 'project', 'name': 'Work'},
          ],
          'labels': [],
          'items': [
            {'id': 'a', 'content': 'First', 'project_id': 'inbox'},
            {'id': 'b', 'content': 'Second', 'project_id': 'inbox'},
          ],
        }),
        200,
      ),
    );
    await TodoistSync(workspace, client: client).sync();
    expect(workspace.projects.map((p) => p['name']), ['Work']);
    final first = workspace.tasks.singleWhere((t) => t.todoistId == 'a');
    final second = workspace.tasks.singleWhere((t) => t.todoistId == 'b');
    await workspace.dropTask(second, beforeId: first.id);
    final reloaded = WorkspaceController(repository);
    await reloaded.load();
    expect(reloaded.visible.map((t) => t.todoistId), ['b', 'a']);
    expect(reloaded.visible.every((t) => t.projectId == null), isTrue);
    await database.close();
  });
  test('text capture resolves priorities and durations', () {
    final capture = TaskCapture.parse('Write notes !Must 1h 1m', [
      Priority('must-id', 'Must', 0xffabcdef, 0),
    ], []);
    expect(capture.title, 'Write notes');
    expect(capture.priorityId, 'must-id');
    expect(capture.minutes, 61);
    expect(TaskCapture.parse('Read 1m', [], []).minutes, 1);
    expect(TaskCapture.parse('Read 1h', [], []).minutes, 60);
  });

  test(
    'sync mirrors projects, labels and parent relationships outside Inbox',
    () async {
      final database = PlannerDatabase.memory();
      final workspace = WorkspaceController(PlannerRepository(database));
      await workspace.load();
      final client = MockClient(
        (request) async => http.Response(
          jsonEncode({
            'projects': [
              {'id': 'p1', 'name': 'Compiler'},
            ],
            'labels': [
              {'id': 'l1', 'name': 'review'},
            ],
            'items': [
              {
                'id': 'child',
                'content': 'Child',
                'project_id': 'p1',
                'parent_id': 'parent',
                'labels': ['review'],
              },
              {
                'id': 'parent',
                'content': 'Parent',
                'project_id': 'p1',
                'labels': [],
              },
            ],
          }),
          200,
        ),
      );
      await TodoistSync(workspace, client: client).sync();
      expect(workspace.visible, isEmpty);
      expect(workspace.labels, contains('review'));
      final project = workspace.projects.single;
      final parent = workspace.tasks.singleWhere(
        (t) => t.todoistId == 'parent',
      );
      final child = workspace.tasks.singleWhere((t) => t.todoistId == 'child');
      expect(child.parentId, parent.id);
      expect(child.projectId, project['id']);
      expect(child.labels, ['review']);
      workspace.navigate('project:${project['id']}');
      expect(workspace.visible.length, 2);
      await database.close();
    },
  );
}
