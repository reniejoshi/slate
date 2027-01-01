import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/task.dart';
import '../state/workspace.dart';

class TodoistSync {
  final http.Client client;
  final WorkspaceController workspace;
  TodoistSync(this.workspace, {http.Client? client})
    : client = client ?? http.Client();

  Future<Map<String, dynamic>> _request(
    List<Map<String, dynamic>> commands,
  ) async {
    final response = await client.post(
      Uri.https('api.todoist.com', '/api/v1/sync'),
      headers: {'Authorization': 'Bearer ${workspace.token}'},
      body: {
        'sync_token': '*',
        'resource_types': '["items","projects","labels"]',
        'commands': jsonEncode(commands),
      },
    );
    if (response.statusCode != 200) {
      throw StateError('Todoist returned HTTP ${response.statusCode}');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final statuses = data['sync_status'] as Map? ?? {};
    if (statuses.values.any((v) => v != 'ok')) {
      throw StateError('Todoist rejected a sync command: $statuses');
    }
    return data;
  }

  Future<void> sync() => workspace.withoutUndo(_sync);

  Future<void> _sync() async {
    workspace.setSyncState('WORKING');
    workspace.refresh();
    try {
      final initial = await _request([]);
      final projectIds = <String, String>{};
      String? inboxProjectId;
      final projectUpdates = <Map<String, dynamic>>[];
      for (final raw in initial['projects'] as List? ?? []) {
        final project = raw as Map<String, dynamic>;
        if (project['is_deleted'] == true) continue;
        final remoteId = project['id'] as String;
        final name = project['name'] as String;
        if (project['is_inbox_project'] == true) {
          inboxProjectId = remoteId;
          projectIds.remove(remoteId);
          final legacy = workspace.projects
              .where((p) => p['todoistId'] == remoteId)
              .firstOrNull;
          if (legacy != null) {
            await workspace.deleteProject(legacy['id'] as String);
          }
          continue;
        }
        final existing =
            workspace.projects
                .where((p) => p['todoistId'] == remoteId)
                .firstOrNull ??
            workspace.projects
                .where((p) => p['todoistId'] == null && p['name'] == name)
                .firstOrNull;
        final id = existing?['id'] as String? ?? workspace.newId();
        final localRename =
            existing != null &&
            existing['todoistName'] == name &&
            existing['name'] != name;
        if (localRename) {
          projectUpdates.add({
            'type': 'project_update',
            'uuid': workspace.newId(),
            'args': {'id': remoteId, 'name': existing['name']},
          });
        }
        projectIds[remoteId] = id;
        await workspace.saveProject({
          ...?existing,
          'id': id,
          'name': localRename ? existing['name'] : name,
          'todoistName': name,
          'todoistId': remoteId,
          if (existing?['color'] == null) 'color': 'A3BE8C',
        });
      }
      if (projectUpdates.isNotEmpty) {
        await _request(projectUpdates);
        for (final update in projectUpdates) {
          final args = update['args'] as Map<String, dynamic>;
          final project = workspace.projects.firstWhere(
            (p) => p['todoistId'] == args['id'],
          );
          await workspace.saveProject({
            ...project,
            'todoistName': args['name'],
          });
        }
      }
      for (final raw in initial['labels'] as List? ?? []) {
        final label = raw as Map<String, dynamic>;
        final name = label['name'] as String?;
        if (label['is_deleted'] != true &&
            name != null &&
            !workspace.labels.contains(name)) {
          workspace.labels.add(name);
        }
      }
      await workspace.saveSettings();
      final localProjects = <String, String>{
        for (final entry in projectIds.entries) entry.value: entry.key,
      };
      final newProjects = workspace.projects
          .where((p) => p['todoistId'] == null)
          .toList();
      if (newProjects.isNotEmpty) {
        final temps = {
          for (final project in newProjects)
            project['id'] as String: workspace.newId(),
        };
        final response = await _request([
          for (final project in newProjects)
            {
              'type': 'project_add',
              'temp_id': temps[project['id']],
              'uuid': workspace.newId(),
              'args': {'name': project['name']},
            },
        ]);
        final mapping = response['temp_id_mapping'] as Map? ?? {};
        for (final project in newProjects) {
          final remoteId = mapping[temps[project['id']]] as String?;
          if (remoteId == null) continue;
          final localId = project['id'] as String;
          localProjects[localId] = remoteId;
          projectIds[remoteId] = localId;
          await workspace.saveProject({
            ...project,
            'todoistId': remoteId,
            'todoistName': project['name'],
          });
        }
      }
      final remote = {
        for (final item in (initial['items'] as List? ?? []))
          (item as Map<String, dynamic>)['id'] as String: item,
      };
      final taskIds = <String, String>{
        for (final task in workspace.tasks)
          if (task.todoistId != null) task.todoistId!: task.id,
      };
      for (final id in remote.keys) {
        taskIds.putIfAbsent(id, workspace.newId);
      }
      Map<String, dynamic> relations(Map<String, dynamic> item) => {
        'projectId': projectIds[item['project_id']],
        'parentId': taskIds[item['parent_id']],
        'labels': List<String>.from(item['labels'] as List? ?? []),
      };
      final metadata = {
        for (final m in await workspace.repository.read('syncmeta'))
          m['id'] as String: m,
      };
      final commands = <Map<String, dynamic>>[];
      final tombstones = await workspace.repository.read('tombstone');
      final deleting = <String>{};
      for (final tombstone in tombstones) {
        final id = tombstone['id'] as String;
        final deleted = DateTime.parse(tombstone['deleted'] as String);
        final item = remote[id];
        final updated = DateTime.tryParse(item?['updated_at'] as String? ?? '');
        if (item == null || updated == null || !updated.isAfter(deleted)) {
          deleting.add(id);
          if (item != null && item['is_deleted'] != true) {
            commands.add({
              'type': 'item_delete',
              'uuid': workspace.newId(),
              'args': {'id': id},
            });
          }
        }
      }
      final additions = <String, Task>{};
      final pushed = <String, Task>{};
      final newTaskIds = {
        for (final task in workspace.tasks)
          if (task.todoistId == null && !task.done) task.id: workspace.newId(),
      };
      final orderedTasks = nestTasks(workspace.tasks).map((entry) => entry.$1);
      for (final task in orderedTasks) {
        final rid = task.todoistId;
        if (rid == null) {
          if (task.done) continue;
          final temp = newTaskIds[task.id]!;
          additions[temp] = task;
          commands.add({
            'type': 'item_add',
            'temp_id': temp,
            'uuid': workspace.newId(),
            'args': {
              'content': task.title,
              if (localProjects[task.projectId ?? ''] != null)
                'project_id': localProjects[task.projectId ?? ''],
              if (task.projectId == null && inboxProjectId != null)
                'project_id': inboxProjectId,
              if (task.parentId != null)
                'parent_id':
                    newTaskIds[task.parentId] ??
                    workspace.tasks
                        .where((t) => t.id == task.parentId)
                        .firstOrNull
                        ?.todoistId,
              'labels': task.labels,
              if (task.scheduled != null)
                'due': {'date': dateText(task.scheduled!)},
            },
          });
          continue;
        }
        final item = remote[rid];
        final meta = metadata[rid];
        final localChanged =
            meta == null || meta['local'] != task.updated.toIso8601String();
        final remoteTime = DateTime.tryParse(
          item?['updated_at'] as String? ?? '',
        );
        final remoteChanged =
            remoteTime != null &&
            meta?['remote'] != remoteTime.toIso8601String();
        // Compare both sides against the last successful exchange before choosing a winner.
        if (remoteChanged &&
            (!localChanged || remoteTime.isAfter(task.updated))) {
          await _pull(task, item!, remoteTime, relations(item));
        } else if (!localChanged && item != null) {
          final updated = Task.fromJson({...task.toJson(), ...relations(item)});
          if (jsonEncode(updated.toJson()) != jsonEncode(task.toJson())) {
            await workspace.putTask(updated);
          }
        } else if (localChanged) {
          commands.add({
            'type': 'item_update',
            'uuid': workspace.newId(),
            'args': {
              'id': rid,
              'content': task.title,
              'labels': task.labels,
              'due': task.scheduled == null
                  ? null
                  : {'date': dateText(task.scheduled!)},
            },
          });
          commands.add({
            'type': task.done ? 'item_close' : 'item_unclose',
            'uuid': workspace.newId(),
            'args': {'id': rid},
          });
          pushed[rid] = task;
        }
      }
      for (final entry in remote.entries) {
        if (deleting.contains(entry.key) ||
            workspace.tasks.any((t) => t.todoistId == entry.key) ||
            entry.value['is_deleted'] == true) {
          continue;
        }
        final item = entry.value;
        final t = Task(
          id: taskIds[entry.key]!,
          projectId: projectIds[item['project_id']],
          parentId: taskIds[item['parent_id']],
          labels: List<String>.from(item['labels'] as List? ?? []),
          title: item['content'] as String,
          todoistId: entry.key,
          updated:
              DateTime.tryParse(item['updated_at'] as String? ?? '') ??
              DateTime.now().toUtc(),
          scheduled: DateTime.tryParse(
            (item['due'] as Map?)?['date'] as String? ?? '',
          ),
          allDay: _isDateOnly((item['due'] as Map?)?['date']),
          deadline: DateTime.tryParse(
            (item['deadline'] as Map?)?['date'] as String? ?? '',
          ),
          done: item['checked'] as bool? ?? false,
          minutes: (item['duration'] as Map?)?['unit'] == 'minute'
              ? (item['duration'] as Map)['amount'] as int?
              : (item['duration'] as Map?)?['unit'] == 'day'
              ? ((item['duration'] as Map)['amount'] as int? ?? 0) * 1440
              : null,
        );
        await workspace.putTask(t);
      }
      final result = commands.isEmpty ? initial : await _request(commands);
      for (final tombstone in tombstones) {
        await workspace.repository.remove('deleted:${tombstone['id']}');
      }
      final mapping = result['temp_id_mapping'] as Map? ?? {};
      for (final entry in additions.entries) {
        final id = mapping[entry.key] as String?;
        if (id != null) {
          final t = entry.value;
          await workspace.putTask(
            Task.fromJson({...t.toJson(), 'todoistId': id}),
          );
          pushed[id] = t;
        }
      }
      final latest = commands.isEmpty ? initial : await _request([]);
      final latestItems = {
        for (final item in (latest['items'] as List? ?? []))
          (item as Map<String, dynamic>)['id'] as String: item,
      };
      for (final t in workspace.tasks) {
        final id = t.todoistId;
        if (id == null) continue;
        final stamp = latestItems[id]?['updated_at'] as String?;
        await workspace.repository.save('syncmeta', 'sync:$id', {
          'id': id,
          'local': t.updated.toIso8601String(),
          'remote': DateTime.tryParse(stamp ?? '')?.toIso8601String(),
        });
      }
      workspace.setSyncState('OK');
    } catch (_) {
      workspace.setSyncState('ERROR');
      rethrow;
    } finally {
      workspace.refresh();
    }
  }

  Future<void> _pull(
    Task task,
    Map<String, dynamic> item,
    DateTime updated,
    Map<String, dynamic> relations,
  ) => workspace.putTask(
    Task.fromJson({
      ...task.toJson(),
      ...relations,
      'title': item['content'],
      'scheduled': (item['due'] as Map?)?['date'],
      'allDay': _isDateOnly((item['due'] as Map?)?['date']),
      'deadline': (item['deadline'] as Map?)?['date'],
      'done': item['checked'] as bool? ?? false,
      'updated': updated.toIso8601String(),
    }),
  );

  bool _isDateOnly(Object? value) => value is String && value.length == 10;
}
