import 'dart:convert';

import '../data/database.dart';

class PlannerRepository {
  final PlannerDatabase database;
  PlannerRepository(this.database);

  Future<List<Map<String, dynamic>>> read(String kind) async {
    final rows = await (database.select(
      database.records,
    )..where((r) => r.kind.equals(kind))).get();
    return rows
        .map((r) => jsonDecode(r.payload) as Map<String, dynamic>)
        .toList();
  }

  Future<void> save(String kind, String id, Map<String, dynamic> value) =>
      database
          .into(database.records)
          .insertOnConflictUpdate(
            RecordsCompanion.insert(
              id: id,
              kind: kind,
              payload: jsonEncode(value),
            ),
          )
          .then((_) {});

  Future<void> remove(String id) => (database.delete(
    database.records,
  )..where((r) => r.id.equals(id))).go().then((_) {});
}
