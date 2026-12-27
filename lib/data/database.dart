import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

class Records extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get payload => text()();
  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Records])
class PlannerDatabase extends _$PlannerDatabase {
  PlannerDatabase() : super(_open());
  PlannerDatabase.memory() : super(NativeDatabase.memory());
  @override
  int get schemaVersion => 1;
}

LazyDatabase _open() => LazyDatabase(() async {
  final directory = await getApplicationSupportDirectory();
  await directory.create(recursive: true);
  return NativeDatabase.createInBackground(
    File(p.join(directory.path, 'slate.sqlite')),
  );
});
