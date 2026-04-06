import 'dart:async';

import 'package:fieldpulse/core/offline/offline_sync_service.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

/// GetX controller that exposes [OfflineSyncService] state reactively so any
/// widget can call `Obx(...)` to rebuild on connectivity / count changes.
class SyncStatusController extends GetxController {
  SyncStatusController(this._service);

  final OfflineSyncService _service;

  final _isOnline = true.obs;
  final _isSyncing = false.obs;
  final _pendingCount = 0.obs;
  final _conflictJobId = Rxn<int>();

  bool get isOnline => _isOnline.value;
  bool get isSyncing => _isSyncing.value;
  int get pendingCount => _pendingCount.value;
  bool get hasPending => _pendingCount.value > 0;
  bool get showBanner => !isOnline || hasPending || isSyncing;

  /// Non-null when a conflict was detected for a job; cleared after shown.
  int? get conflictJobId => _conflictJobId.value;

  void clearConflict() => _conflictJobId.value = null;

  // ValueNotifier listener closures (needed to call removeListener).
  late final VoidCallback _onlineL;
  late final VoidCallback _syncingL;
  late final VoidCallback _countL;
  StreamSubscription<int>? _conflictSub;

  @override
  void onInit() {
    super.onInit();
    _onlineL = () => _isOnline.value = _service.isOnline.value;
    _syncingL = () => _isSyncing.value = _service.isSyncing.value;
    _countL = () => _pendingCount.value = _service.pendingCount.value;

    _service.isOnline.addListener(_onlineL);
    _service.isSyncing.addListener(_syncingL);
    _service.pendingCount.addListener(_countL);

    _conflictSub = _service.conflictStream.stream.listen((jobId) {
      _conflictJobId.value = jobId;
    });

    // Seed current values.
    _isOnline.value = _service.isOnline.value;
    _isSyncing.value = _service.isSyncing.value;
    _pendingCount.value = _service.pendingCount.value;
  }

  @override
  void onClose() {
    _service.isOnline.removeListener(_onlineL);
    _service.isSyncing.removeListener(_syncingL);
    _service.pendingCount.removeListener(_countL);
    _conflictSub?.cancel();
    super.onClose();
  }

  Future<void> syncNow() => _service.syncNow();
  Future<void> refreshCount() => _service.refreshCount();
}
