import 'package:drift/drift.dart';

/// Pending media uploads (photos / signatures) that survive app restarts.
///
/// Items move through: pending → uploading → [deleted on success]
/// On failure the retry counter increments; items are abandoned after 4 attempts.
@DataClassName('SyncQueueRow')
class SyncQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get jobId => integer()();
  TextColumn get fieldKey => text()();

  /// Absolute path to the local file (JPEG for photos, PNG for signatures).
  TextColumn get filePath => text()();

  /// 'photo' | 'signature'
  TextColumn get mediaType => text()();

  /// JSON blob: {"latitude":…,"longitude":…,"timestamp":"…"}
  TextColumn get metaJson => text().withDefault(const Constant('{}'))();

  /// 'pending' | 'uploading' | 'failed'
  TextColumn get status => text().withDefault(const Constant('pending'))();

  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
