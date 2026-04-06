import 'dart:convert';

import 'package:fieldpulse/core/database/app_database.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';

/// Persists jobs, job details, and pending checklist drafts in the [AppDatabase]
/// key-value store so the app can function without a network connection.
///
/// Key scheme:
///   `cache:job_list:{techId}:{fromIso}:{toIso}` → JSON array of [JobSummary]
///   `cache:job_detail:{jobId}`                   → JSON of [JobDetail]
///   `offline:checklist:{jobId}`                  → JSON of [ChecklistDraft]
class JobCacheRepository {
  const JobCacheRepository(this._db);

  final AppDatabase _db;

  // ── Job list ───────────────────────────────────────────────────────────────

  String _listKey(int techId, String from, String to) =>
      'cache:job_list:$techId:$from:$to';

  Future<void> cacheJobList({
    required int technicianId,
    required String fromIso,
    required String toIso,
    required List<JobSummary> jobs,
  }) async {
    final encoded = jsonEncode(jobs.map(_summaryToJson).toList());
    await _db.kvSet(_listKey(technicianId, fromIso, toIso), encoded);
    // Also cache each summary individually so detail screens can fall back
    // to them when the full detail hasn't been fetched yet.
    for (final job in jobs) {
      await _db.kvSet(_summaryKey(job.id), jsonEncode(_summaryToJson(job)));
    }
  }

  Future<List<JobSummary>?> getCachedJobList({
    required int technicianId,
    required String fromIso,
    required String toIso,
  }) async {
    final row = await _db.kvGet(_listKey(technicianId, fromIso, toIso));
    if (row == null) return null;
    try {
      final list = jsonDecode(row.value) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(JobSummary.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  // ── Individual summary (by job ID) ────────────────────────────────────────

  static String _summaryKey(int jobId) => 'cache:job_summary:$jobId';

  Future<void> cacheJobSummary(int jobId, JobSummary summary) =>
      _db.kvSet(_summaryKey(jobId), jsonEncode(_summaryToJson(summary)));

  Future<JobSummary?> getCachedJobSummary(int jobId) async {
    final row = await _db.kvGet(_summaryKey(jobId));
    if (row == null) return null;
    try {
      return JobSummary.fromJson(
          jsonDecode(row.value) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Updates only the `status` field inside the cached summary and detail,
  /// so the UI reflects an offline action (e.g. queued job start) immediately.
  Future<void> updateCachedJobStatus(int jobId, String newStatus) async {
    // Update summary cache.
    final summaryRow = await _db.kvGet(_summaryKey(jobId));
    if (summaryRow != null) {
      try {
        final m = Map<String, dynamic>.from(
            jsonDecode(summaryRow.value) as Map<String, dynamic>);
        m['status'] = newStatus;
        await _db.kvSet(_summaryKey(jobId), jsonEncode(m));
      } catch (_) {}
    }
    // Update detail cache.
    final detailRow = await _db.kvGet(_detailKey(jobId));
    if (detailRow != null) {
      try {
        final m = Map<String, dynamic>.from(
            jsonDecode(detailRow.value) as Map<String, dynamic>);
        m['status'] = newStatus;
        await _db.kvSet(_detailKey(jobId), jsonEncode(m));
      } catch (_) {}
    }
  }

  // ── Job detail ─────────────────────────────────────────────────────────────

  String _detailKey(int jobId) => 'cache:job_detail:$jobId';

  Future<void> cacheJobDetail(JobDetail detail) async {
    await _db.kvSet(_detailKey(detail.summary.id), jsonEncode(_detailToJson(detail)));
  }

  Future<JobDetail?> getCachedJobDetail(int jobId) async {
    final row = await _db.kvGet(_detailKey(jobId));
    if (row == null) return null;
    try {
      return JobDetail.fromJson(jsonDecode(row.value) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  // ── Checklist drafts ───────────────────────────────────────────────────────

  String _draftKey(int jobId) => 'offline:checklist:$jobId';

  /// Saves (or updates) a local checklist draft for [jobId].
  ///
  /// [status] tracks the queue lifecycle: `'draft'` | `'queued'` | `'conflict'`.
  /// [checklistStatus] is the intended value sent to the server on sync:
  /// `'draft'` (save progress) or `'submitted'` (complete the job).
  /// [serverUpdatedAt] is the ISO timestamp of the server's last `updated_at`
  /// at the time the user last fetched the response — used for conflict detection.
  Future<void> saveChecklistDraft({
    required int jobId,
    required Map<String, dynamic> fieldValues,
    String? serverUpdatedAt,
    String status = 'draft',
    String checklistStatus = 'draft',
  }) async {
    await _db.kvSet(
      _draftKey(jobId),
      jsonEncode({
        'job_id': jobId,
        'field_values': fieldValues,
        'server_updated_at': serverUpdatedAt,
        'local_updated_at': DateTime.now().toIso8601String(),
        'status': status,
        'checklist_status': checklistStatus,
      }),
    );
  }

  Future<ChecklistDraft?> getChecklistDraft(int jobId) async {
    final row = await _db.kvGet(_draftKey(jobId));
    if (row == null) return null;
    try {
      return ChecklistDraft.fromJson(
          jsonDecode(row.value) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Returns every pending checklist draft (any status).
  Future<List<ChecklistDraft>> getAllPendingDrafts() async {
    final rows = await _db.kvGetPrefix('offline:checklist:');
    return rows
        .map((r) {
          try {
            return ChecklistDraft.fromJson(
                jsonDecode(r.value) as Map<String, dynamic>);
          } catch (_) {
            return null;
          }
        })
        .whereType<ChecklistDraft>()
        .toList();
  }

  Future<void> deleteChecklistDraft(int jobId) =>
      _db.kvDelete(_draftKey(jobId));

  Future<void> markDraftQueued(int jobId) async {
    final draft = await getChecklistDraft(jobId);
    if (draft == null) return;
    await saveChecklistDraft(
      jobId: draft.jobId,
      fieldValues: draft.fieldValues,
      serverUpdatedAt: draft.serverUpdatedAt,
      status: 'queued',
      checklistStatus: draft.checklistStatus,
    );
  }

  Future<void> markDraftConflict(int jobId) async {
    final draft = await getChecklistDraft(jobId);
    if (draft == null) return;
    await saveChecklistDraft(
      jobId: draft.jobId,
      fieldValues: draft.fieldValues,
      serverUpdatedAt: draft.serverUpdatedAt,
      status: 'conflict',
      checklistStatus: draft.checklistStatus,
    );
  }

  // ── Pending job-start queue ────────────────────────────────────────────────

  static String _pendingStartKey(int jobId) => 'offline:job_start:$jobId';

  /// Queues a job-start action to be replayed on the server when connectivity
  /// is restored.  GPS coordinates are captured at the moment the user taps
  /// "Start" so they are accurate even if the sync happens later.
  Future<void> queueJobStart({
    required int jobId,
    required double latitude,
    required double longitude,
    double? siteLatitude,
    double? siteLongitude,
  }) =>
      _db.kvSet(
        _pendingStartKey(jobId),
        jsonEncode({
          'job_id': jobId,
          'latitude': latitude,
          'longitude': longitude,
          'site_latitude': siteLatitude,
          'site_longitude': siteLongitude,
          'queued_at': DateTime.now().toIso8601String(),
        }),
      );

  Future<List<Map<String, dynamic>>> getPendingJobStarts() async {
    final rows = await _db.kvGetPrefix('offline:job_start:');
    return rows
        .map((r) {
          try {
            return jsonDecode(r.value) as Map<String, dynamic>;
          } catch (_) {
            return null;
          }
        })
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  Future<void> deletePendingJobStart(int jobId) =>
      _db.kvDelete(_pendingStartKey(jobId));

  // ── JSON serialisation helpers ─────────────────────────────────────────────

  static Map<String, dynamic> _summaryToJson(JobSummary j) => {
        'id': j.id,
        'customer_name': j.customerName,
        'customer_phone': j.customerPhone,
        'address': j.address,
        'description': j.description,
        'notes': j.notes,
        'status': j.status,
        'scheduled_start': j.scheduledStart.toIso8601String(),
        'scheduled_end': j.scheduledEnd.toIso8601String(),
        'assigned_technician_id': j.assignedTechnicianId,
        'assigned_technician_name': j.assignedTechnicianName,
        'checklist_schema_id': j.checklistSchemaId,
        'latitude': j.latitude,
        'longitude': j.longitude,
      };

  static Map<String, dynamic> _detailToJson(JobDetail d) {
    final base = _summaryToJson(d.summary);
    final schema = d.checklistSchema;
    if (schema != null) {
      base['checklist_schema'] = {
        'id': schema.id,
        'job_type': schema.jobType,
        'version': schema.version,
        'fields': schema.fields,
        'created_at': schema.createdAt.toIso8601String(),
      };
    }
    final cr = d.checklistResponse;
    if (cr != null) {
      base['checklist_response'] = {
        'id': cr.id,
        'technician': cr.technicianId,
        'field_values': cr.fieldValues,
        'status': cr.status,
        'submitted_at': cr.submittedAt?.toIso8601String(),
        'synced_at': cr.syncedAt?.toIso8601String(),
        'created_at': cr.createdAt.toIso8601String(),
        'updated_at': cr.updatedAt.toIso8601String(),
        'media_uploads': cr.mediaUploads
            .map((m) => {
                  'id': m.id,
                  'field_key': m.fieldKey,
                  'media_type': m.mediaType,
                  'url': m.url,
                  'upload_status': m.uploadStatus,
                })
            .toList(),
      };
    }
    return base;
  }
}

// ── Model ──────────────────────────────────────────────────────────────────

/// A locally persisted checklist draft waiting to be synced with the server.
class ChecklistDraft {
  const ChecklistDraft({
    required this.jobId,
    required this.fieldValues,
    required this.localUpdatedAt,
    this.serverUpdatedAt,
    this.status = 'draft',
    this.checklistStatus = 'draft',
  });

  final int jobId;
  final Map<String, dynamic> fieldValues;
  final DateTime localUpdatedAt;

  /// ISO string of the server's `updated_at` when the user last fetched data.
  /// Used to detect server-side changes that conflict with local edits.
  final String? serverUpdatedAt;

  /// Queue lifecycle: `'draft'` — being edited; `'queued'` — ready to sync;
  /// `'conflict'` — needs resolution.
  final String status;

  /// The value sent to the server's `status` field on sync:
  /// `'draft'` for save-progress, `'submitted'` for job-completion.
  final String checklistStatus;

  bool get isDraft => status == 'draft';
  bool get isQueued => status == 'queued';
  bool get isConflict => status == 'conflict';
  bool get isSubmission => checklistStatus == 'submitted';

  factory ChecklistDraft.fromJson(Map<String, dynamic> j) => ChecklistDraft(
        jobId: j['job_id'] as int? ?? 0,
        fieldValues: Map<String, dynamic>.from(
          (j['field_values'] as Map?)?.cast<String, dynamic>() ?? {},
        ),
        localUpdatedAt:
            DateTime.tryParse(j['local_updated_at']?.toString() ?? '') ??
                DateTime.now(),
        serverUpdatedAt: j['server_updated_at']?.toString(),
        status: j['status']?.toString() ?? 'draft',
        checklistStatus: j['checklist_status']?.toString() ?? 'draft',
      );

  ChecklistDraft copyWith({
    String? status,
    String? checklistStatus,
    Map<String, dynamic>? fieldValues,
  }) =>
      ChecklistDraft(
        jobId: jobId,
        fieldValues: fieldValues ?? this.fieldValues,
        localUpdatedAt: localUpdatedAt,
        serverUpdatedAt: serverUpdatedAt,
        status: status ?? this.status,
        checklistStatus: checklistStatus ?? this.checklistStatus,
      );
}
