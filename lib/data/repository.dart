import 'dart:async';
import 'dart:convert';

import '../data/database.dart';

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
    final before = recording ? await _readRecord(id) : null;
    final payload = jsonEncode(value);
    await database
        .into(database.records)
        .insertOnConflictUpdate(
          RecordsCompanion.insert(id: id, kind: kind, payload: payload),
        )
        .then((_) {});
    if (recording) _record(id, before, (kind: kind, payload: payload));
  }

  Future<void> remove(String id) async {
    final recording = Zone.current[_recordingKey] != null;
    final before = recording ? await _readRecord(id) : null;
    await (database.delete(
      database.records,
    )..where((r) => r.id.equals(id))).go();
    if (recording) _record(id, before, null);
  }
}

typedef _Record = ({String kind, String payload});
typedef _RecordChange = ({_Record? before, _Record? after});
