import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:fieldpulse/core/database/app_database.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import 'package:fieldpulse/core/offline/offline_sync_service.dart';
import 'package:fieldpulse/core/offline/sync_status_controller.dart';
import 'package:fieldpulse/core/offline/widgets/sync_status_banner.dart';
import '../../../helpers/fake_connectivity_service.dart';
import '../../../helpers/fake_jobs_repository.dart';
import '../../../helpers/fake_sync_queue_worker.dart';

/// Builds a real [OfflineSyncService] wired to an in-memory DB.
/// All dependencies are fakes so no network/filesystem I/O happens.
OfflineSyncService _makeSvc(AppDatabase db,
    {bool initiallyOnline = true}) =>
    OfflineSyncService(
      jobsRepository: FakeJobsRepository(),
      cacheRepository: JobCacheRepository(db),
      connectivityService: FakeConnectivityService(initiallyOnline: initiallyOnline),
      syncQueueWorker: FakeSyncQueueWorker(),
      database: db,
    );

/// Pumps a [SyncStatusBanner] inside a real GetMaterialApp after manually
/// pushing the desired [isOnline], [isSyncing] and [pendingCount] state onto
/// the service.
Future<({AppDatabase db, OfflineSyncService svc})> _pump(
  WidgetTester tester, {
  required bool isOnline,
  required bool isSyncing,
  required int pendingCount,
}) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final svc = _makeSvc(db, initiallyOnline: isOnline);
  // Push the exact state the test wants to observe.
  svc.isOnline.value = isOnline;
  svc.isSyncing.value = isSyncing;
  svc.pendingCount.value = pendingCount;

  Get.put(SyncStatusController(svc));

  await tester.pumpWidget(
    GetMaterialApp(
      home: Scaffold(
        body: Column(children: const [SyncStatusBanner()]),
      ),
    ),
  );
  await tester.pump();
  return (db: db, svc: svc);
}

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  // ── Hidden when fully synced ─────────────────────────────────────────────

  testWidgets('hidden when online, not syncing and no pending items',
      (tester) async {
    final (:db, svc: _) = await _pump(tester,
        isOnline: true, isSyncing: false, pendingCount: 0);

    expect(find.textContaining('Offline'), findsNothing);
    expect(find.text('Sync Now'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await db.close();
  });

  // ── Offline states ────────────────────────────────────────────────────────

  testWidgets('shows "Offline — changes are saved locally" with no pending',
      (tester) async {
    final (:db, svc: _) = await _pump(tester,
        isOnline: false, isSyncing: false, pendingCount: 0);

    expect(find.textContaining('Offline — changes'), findsOneWidget);
    expect(find.text('Sync Now'), findsNothing);

    await db.close();
  });

  testWidgets('shows "Offline · N jobs pending upload" when pending > 0',
      (tester) async {
    final (:db, svc: _) = await _pump(tester,
        isOnline: false, isSyncing: false, pendingCount: 3);

    expect(find.textContaining('Offline · 3 jobs pending upload'), findsOneWidget);
    expect(find.text('Sync Now'), findsNothing); // offline → no sync button

    await db.close();
  });

  testWidgets('uses singular "job" when pendingCount == 1 and offline',
      (tester) async {
    final (:db, svc: _) = await _pump(tester,
        isOnline: false, isSyncing: false, pendingCount: 1);

    expect(find.textContaining('1 job pending'), findsOneWidget);
    // Must not say "jobs" (plural).
    final texts = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').toList();
    expect(texts.any((t) => t.contains('1 jobs')), isFalse);

    await db.close();
  });

  // ── Online with pending items ─────────────────────────────────────────────

  testWidgets('shows pending count and Sync Now button when online + pending',
      (tester) async {
    final (:db, :svc) = await _pump(tester,
        isOnline: true, isSyncing: false, pendingCount: 2);

    expect(find.textContaining('2 jobs pending upload'), findsOneWidget);
    expect(find.text('Sync Now'), findsOneWidget);

    // Tapping Sync Now must not throw.
    await tester.tap(find.text('Sync Now'));
    await tester.pump();

    await db.close();
  });

  testWidgets('uses singular "job" when pendingCount == 1 and online',
      (tester) async {
    final (:db, svc: _) = await _pump(tester,
        isOnline: true, isSyncing: false, pendingCount: 1);

    expect(find.textContaining('1 job pending'), findsOneWidget);
    final texts = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').toList();
    expect(texts.any((t) => t.contains('1 jobs')), isFalse);

    await db.close();
  });

  // ── Syncing state ─────────────────────────────────────────────────────────

  testWidgets('shows "Syncing" label and spinner when isSyncing is true',
      (tester) async {
    final (:db, svc: _) = await _pump(tester,
        isOnline: true, isSyncing: true, pendingCount: 1);

    expect(find.textContaining('Syncing'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // Sync Now must be hidden during active sync.
    expect(find.text('Sync Now'), findsNothing);

    await db.close();
  });

  // ── Reactive state changes ────────────────────────────────────────────────

  testWidgets('banner hides when pendingCount drops to 0 after sync',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final svc = _makeSvc(db, initiallyOnline: true);
    svc.isOnline.value = true;
    svc.isSyncing.value = false;
    svc.pendingCount.value = 2;
    Get.put(SyncStatusController(svc));

    await tester.pumpWidget(
      GetMaterialApp(
        home: Scaffold(
          body: Column(children: const [SyncStatusBanner()]),
        ),
      ),
    );
    await tester.pump();

    // Banner should be visible now.
    expect(find.textContaining('2 jobs'), findsOneWidget);

    // Simulate sync completing: pending drops to 0.
    svc.pendingCount.value = 0;
    await tester.pump();

    // Banner should now be hidden.
    expect(find.textContaining('2 jobs'), findsNothing);
    expect(find.text('Sync Now'), findsNothing);

    await db.close();
  });
}
