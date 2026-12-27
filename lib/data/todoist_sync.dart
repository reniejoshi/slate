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
        'resource_types': '["items"]',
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

  Future<void> sync() async {
    workspace.setSyncState('WORKING');
    workspace.refresh();
    try {
      final initial = await _request([]);
      final remote = {
        for (final item in (initial['items'] as List? ?? []))
          (item as Map<String, dynamic>)['id'] as String: item,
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
      for (final task in List<Task>.of(workspace.tasks)) {
        final rid = task.todoistId;
        if (rid == null) {
          if (task.done) continue;
          final temp = workspace.newId();
          additions[temp] = task;
          commands.add({
            'type': 'item_add',
            'temp_id': temp,
            'uuid': workspace.newId(),
            'args': {
              'content': task.title,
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
          await _pull(task, item!, remoteTime);
        } else if (localChanged) {
          commands.add({
            'type': 'item_update',
            'uuid': workspace.newId(),
            'args': {
              'id': rid,
              'content': task.title,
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
          id: workspace.newId(),
          title: item['content'] as String,
          todoistId: entry.key,
          updated:
              DateTime.tryParse(item['updated_at'] as String? ?? '') ??
              DateTime.now().toUtc(),
          scheduled: DateTime.tryParse(
            (item['due'] as Map?)?['date'] as String? ?? '',
          ),
          deadline: DateTime.tryParse(
            (item['deadline'] as Map?)?['date'] as String? ?? '',
          ),
          done: item['checked'] as bool? ?? false,
          minutes: (item['duration'] as Map?)?['unit'] == 'minute'
              ? (item['duration'] as Map)['amount'] as int? ?? 30
              : 30,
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

  Future<void> _pull(Task task, Map<String, dynamic> item, DateTime updated) =>
      workspace.putTask(
        Task.fromJson({
          ...task.toJson(),
          'title': item['content'],
          'scheduled': (item['due'] as Map?)?['date'],
          'deadline': (item['deadline'] as Map?)?['date'],
          'done': item['checked'] as bool? ?? false,
          'updated': updated.toIso8601String(),
        }),
      );
}
