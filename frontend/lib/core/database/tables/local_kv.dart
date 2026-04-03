import 'package:drift/drift.dart';

/// Simple key-value rows for local cache; bump [AppDatabase.schemaVersion] when you change this table.
@DataClassName('LocalKvRow')
class LocalKv extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
