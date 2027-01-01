import 'dart:async';
import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../data/database.dart';
import '../models/task_activity.dart';

class PlannerRepository {
  final PlannerDatabase database;
  PlannerRepository(this.database);
  final _recordingKey = Object();
  final _suppressedKey = Object();
  final _history = <Map<String, _RecordChange>>[];

  bool get canUndo => _history.isNotEmpty;

  Future<T> withoutUndo<T>(Future<T> Function() action) =>
      runZoned(action, zoneValues: {_suppressedKey: true});

  Future<T> recordChanges<T>(Future<T> Function() action) async {
    if (Zone.current[_suppressedKey] == true ||
        Zone.current[_recordingKey] != null) {
      return action();
    }
    final changes = <String, _RecordChange>{};
    try {
      return await runZoned(action, zoneValues: {_recordingKey: changes});
    } finally {
      changes.removeWhere((_, change) => change.before == change.after);
      if (changes.isNotEmpty) {
        _history.add(changes);
        if (_history.length > 50) _history.removeAt(0);
      }
    }
  }

  Future<_Record?> _readRecord(String id) async {
    final row = await (database.select(
      database.records,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    return row == null ? null : (kind: row.kind, payload: row.payload);
  }

  void _record(String id, _Record? before, _Record? after) {
    final changes = Zone.current[_recordingKey] as Map<String, _RecordChange>?;
    if (changes == null) return;
    final existing = changes[id];
    changes[id] = (
      before: existing == null ? before : existing.before,
      after: after,
    );
  }

  Future<bool> undo() async {
    if (_history.isEmpty) return false;
    final changes = _history.last;
    await database.transaction(() async {
      for (final entry in changes.entries) {
        final current = await _readRecord(entry.key);
        if (current != entry.value.after) {
          throw StateError(
            'This item changed since the action. Undo was not applied.',
          );
        }
      }
      for (final entry in changes.entries) {
        final previous = entry.value.before;
        await _recordActivity(entry.key, entry.value.after, previous);
        if (previous == null) {
          await (database.delete(
            database.records,
          )..where((r) => r.id.equals(entry.key))).go();
        } else {
          await database
              .into(database.records)
              .insertOnConflictUpdate(
                RecordsCompanion.insert(
                  id: entry.key,
                  kind: previous.kind,
                  payload: previous.payload,
                ),
              );
        }
      }
    });
    _history.removeLast();
    return true;
  }

  Future<List<Map<String, dynamic>>> read(String kind) async {
    final rows = await (database.select(
      database.records,
    )..where((r) => r.kind.equals(kind))).get();
    return rows
        .map((r) => jsonDecode(r.payload) as Map<String, dynamic>)
        .toList();
  }

  Future<void> save(String kind, String id, Map<String, dynamic> value) async {
    final recording = Zone.current[_recordingKey] != null;
    final payload = jsonEncode(value);
    await database.transaction(() async {
      final before = recording || kind == 'task' ? await _readRecord(id) : null;
      await database
          .into(database.records)
          .insertOnConflictUpdate(
            RecordsCompanion.insert(id: id, kind: kind, payload: payload),
          );
      final after = (kind: kind, payload: payload);
      if (kind == 'task') await _recordActivity(id, before, after);
      if (recording) _record(id, before, after);
    });
  }

  Future<void> remove(String id) async {
    final recording = Zone.current[_recordingKey] != null;
    await database.transaction(() async {
      final before = await _readRecord(id);
      await (database.delete(
        database.records,
      )..where((r) => r.id.equals(id))).go();
      await _recordActivity(id, before, null);
      if (recording) _record(id, before, null);
    });
  }

  Future<void> _recordActivity(
    String id,
    _Record? before,
    _Record? after,
  ) async {
    if ((before?.kind != 'task' && after?.kind != 'task') || before == after)
      return;
    final old = before?.kind == 'task'
        ? jsonDecode(before!.payload) as Map<String, dynamic>
        : null;
    final current = after?.kind == 'task'
        ? jsonDecode(after!.payload) as Map<String, dynamic>
        : null;
    if (old != null && current != null) {
      final oldFields = Map<String, dynamic>.of(old)
        ..remove('updated')
        ..remove('order');
      final newFields = Map<String, dynamic>.of(current)
        ..remove('updated')
        ..remove('order');
      if (jsonEncode(oldFields) == jsonEncode(newFields)) return;
    }
    final type = current == null
        ? TaskActivityType.deleted
        : old == null
        ? TaskActivityType.added
        : old['done'] != true && current['done'] == true
        ? TaskActivityType.completed
        : old['done'] == true && current['done'] != true
        ? TaskActivityType.reopened
        : TaskActivityType.edited;
    final task = current ?? old!;
    final activity = TaskActivity(
      id: const Uuid().v4(),
      taskId: id,
      title: task['title'] as String,
      projectId: task['projectId'] as String?,
      timestamp: DateTime.now(),
      type: type,
    );
    await database
        .into(database.records)
        .insert(
          RecordsCompanion.insert(
            id: activity.id,
            kind: 'activity',
            payload: jsonEncode(activity.toJson()),
          ),
        );
  }
}

typedef _Record = ({String kind, String payload});
typedef _RecordChange = ({_Record? before, _Record? after});
