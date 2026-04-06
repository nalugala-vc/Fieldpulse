import 'package:fieldpulse/features/technicians/jobs/data/sync_queue_worker.dart';

/// Fake [SyncQueueWorker] that records calls without touching the filesystem
/// or making HTTP requests.
class FakeSyncQueueWorker implements SyncQueueWorker {
  int processQueueCallCount = 0;
  final List<
      ({
        int jobId,
        String fieldKey,
        String filePath,
        String mediaType
      })> enqueueCalls = [];

  @override
  void Function(String fieldKey, bool success, String mediaType)?
      onItemSettled;

  @override
  Future<void> processQueue() async => processQueueCallCount++;

  @override
  Future<void> enqueue({
    required int jobId,
    required String fieldKey,
    required String filePath,
    required String mediaType,
    double? latitude,
    double? longitude,
    String? timestamp,
  }) async {
    enqueueCalls.add((
      jobId: jobId,
      fieldKey: fieldKey,
      filePath: filePath,
      mediaType: mediaType,
    ));
  }
}
