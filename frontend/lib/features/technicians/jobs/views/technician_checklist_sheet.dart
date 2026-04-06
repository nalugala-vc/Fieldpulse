import 'dart:async';

import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/network/connectivity_service.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import 'package:fieldpulse/core/offline/sync_status_controller.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/technicians/jobs/data/photo_pipeline.dart';
import 'package:fieldpulse/features/technicians/jobs/data/sync_queue_worker.dart';
import 'package:fieldpulse/features/technicians/jobs/views/photo_preview_screen.dart';
import 'package:fieldpulse/features/technicians/jobs/views/signature_capture_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

// ── Local-only media record (before a successful upload) ────────────────────
typedef _LocalMedia = ({String filePath, Uint8List bytes});

/// Full-screen-height bottom sheet for assigned technicians to fill the job checklist.
class TechnicianChecklistSheet extends StatefulWidget {
  const TechnicianChecklistSheet({
    super.key,
    required this.jobDetail,
    this.jobsRepository,
    this.syncQueueWorker,
  });

  final JobDetail jobDetail;
  final JobsRepository? jobsRepository;
  final SyncQueueWorker? syncQueueWorker;

  @override
  State<TechnicianChecklistSheet> createState() =>
      _TechnicianChecklistSheetState();
}

class _TechnicianChecklistSheetState extends State<TechnicianChecklistSheet> {
  late final JobsRepository _jobs =
      widget.jobsRepository ?? getIt<JobsRepository>();
  late final SyncQueueWorker _worker =
      widget.syncQueueWorker ?? getIt<SyncQueueWorker>();
  late final JobCacheRepository? _cacheRepo = getIt.isRegistered<JobCacheRepository>()
      ? getIt<JobCacheRepository>()
      : null;
  late final ConnectivityService? _connectivity = getIt.isRegistered<ConnectivityService>()
      ? getIt<ConnectivityService>()
      : null;
  final _picker = ImagePicker();

  // Auto-save debounce timer.
  Timer? _autoSaveTimer;

  // ── Form state ──────────────────────────────────────────────────────────────
  final Map<String, TextEditingController> _textCtrls = {};
  final Map<String, bool> _checkboxValues = {};
  final Map<String, String?> _selectValue = {};
  final Map<String, Set<String>> _multiSelected = {};
  final Map<String, DateTime?> _dateTimeValue = {};

  // ── Media state (uploaded) ──────────────────────────────────────────────────
  final Map<String, List<ChecklistMediaRef>> _mediaByField = {};

  // ── Locally captured media (pending upload) ─────────────────────────────────
  /// Photos confirmed by user but awaiting upload (or queued on failure).
  final Map<String, List<_LocalMedia>> _localPhotos = {};

  /// Signature captured but awaiting upload (or queued on failure).
  final Map<String, _LocalMedia?> _localSignature = {};

  // ── Loading state ───────────────────────────────────────────────────────────
  bool _submitting = false;
  bool _loadingDraft = true;
  final Map<String, bool> _fieldUploading = {};

  // ── Getters ─────────────────────────────────────────────────────────────────
  JobSummary get _j => widget.jobDetail.summary;
  ChecklistSchemaRef get _schema => widget.jobDetail.checklistSchema!;
  bool get _anyBusy =>
      _submitting || _fieldUploading.values.any((v) => v == true);

  // ── Lifecycle ───────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    // Boot the form with the server response first (synchronously), then
    // check for a newer local draft and replace values if found.  Keeping
    // this async avoids blocking initState while still guaranteeing the form
    // never flashes empty then snaps to draft values mid-edit.
    unawaited(_initFormValues());
    // Kick off retry of any pending queue items from previous sessions.
    _worker.processQueue();
  }

  Future<void> _initFormValues() async {
    final existing = widget.jobDetail.checklistResponse;

    // Prefer local draft when it is newer than the server-saved response.
    // This covers the offline-draft and server-error-queued cases.
    Map<String, dynamic> values = existing?.fieldValues ?? {};
    final draft = await _cacheRepo?.getChecklistDraft(_j.id);
    if (draft != null) {
      final draftIsNewer = existing == null ||
          draft.localUpdatedAt.isAfter(existing.updatedAt);
      if (draftIsNewer) {
        values = draft.fieldValues;
      }
    }

    if (!mounted) return;

    for (final raw in _schema.fields) {
      if (raw is! Map) continue;
      final m = raw.cast<String, dynamic>();
      final key = m['key']?.toString() ?? '';
      if (key.isEmpty) continue;
      final type = m['type']?.toString() ?? 'text';

      switch (type) {
        case 'text':
        case 'text_area':
          _textCtrls[key] = TextEditingController(
            text: values[key]?.toString() ?? '',
          );
        case 'number':
          final v = values[key];
          _textCtrls[key] = TextEditingController(
            text:
                v == null ? '' : (v is num ? _stripNumString(v) : v.toString()),
          );
        case 'select':
          final opts = _optionsFor(m);
          final raw = values[key]?.toString();
          _selectValue[key] = raw != null && opts.contains(raw) ? raw : null;
        case 'multi_select':
          final opts = _optionsFor(m).toSet();
          final chosen = <String>{};
          final raw = values[key];
          if (raw is List) {
            for (final e in raw) {
              final s = e.toString();
              if (opts.contains(s)) chosen.add(s);
            }
          }
          _multiSelected[key] = chosen;
        case 'date_time':
          final s = values[key]?.toString();
          _dateTimeValue[key] =
              (s != null && s.isNotEmpty) ? DateTime.tryParse(s) : null;
        case 'checkbox':
          final v = values[key];
          _checkboxValues[key] = v == true || v == 'true' || v == '1';
        case 'photo':
        case 'signature':
          break;
        default:
          _textCtrls[key] = TextEditingController(
            text: values[key]?.toString() ?? '',
          );
      }
    }

    if (existing != null) {
      for (final m in existing.mediaUploads) {
        _mediaByField.putIfAbsent(m.fieldKey, () => []).add(m);
      }
    }

    // Attach auto-save listener to all text controllers.
    for (final ctrl in _textCtrls.values) {
      ctrl.addListener(_scheduleAutoSave);
    }

    setState(() => _loadingDraft = false);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Offline draft helpers ────────────────────────────────────────────────────

  /// Schedules a debounced local auto-save (1.2 s after last change).
  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 1200), _autoSaveDraft);
  }

  Future<void> _autoSaveDraft() async {
    try {
      await _cacheRepo?.saveChecklistDraft(
        jobId: _j.id,
        fieldValues: _collectFieldValues(),
        serverUpdatedAt:
            widget.jobDetail.checklistResponse?.updatedAt.toIso8601String(),
      );
    } catch (_) {}
  }

  // ── Schema helpers ──────────────────────────────────────────────────────────

  int _maxPhotosFor(Map<String, dynamic> m) {
    final n = m['max_photos'];
    var v = n is int ? n : (int.tryParse('$n') ?? 4);
    return v.clamp(1, 20);
  }

  int? _maxLengthFor(Map<String, dynamic> m) {
    final n = m['max_length'];
    if (n is int) return n;
    return int.tryParse('$n');
  }

  List<String> _optionsFor(Map<String, dynamic> m) {
    final o = m['options'];
    if (o is! List) return [];
    return o.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
  }

  double? _minDouble(Map<String, dynamic> m) {
    final v = m['min'];
    if (v is num) return v.toDouble();
    return double.tryParse('$v');
  }

  double? _maxDouble(Map<String, dynamic> m) {
    final v = m['max'];
    if (v is num) return v.toDouble();
    return double.tryParse('$v');
  }

  String _stripNumString(num v) {
    final x = v.toDouble();
    return x == x.roundToDouble() ? x.round().toString() : x.toString();
  }

  String? _numberHint(Map<String, dynamic> m) {
    final minV = _minDouble(m);
    final maxV = _maxDouble(m);
    if (minV != null && maxV != null) return 'Between $minV and $maxV';
    if (minV != null) return 'Min $minV';
    if (maxV != null) return 'Max $maxV';
    return null;
  }

  // ── Date-time picker ────────────────────────────────────────────────────────

  Future<void> _pickDateTime(String key) async {
    final initial = _dateTimeValue[key] ?? DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDate: DateTime(initial.year, initial.month, initial.day),
    );
    if (!mounted || d == null) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || t == null) return;
    setState(() {
      _dateTimeValue[key] =
          DateTime(d.year, d.month, d.day, t.hour, t.minute);
    });
    _scheduleAutoSave();
  }

  // ── D8: Photo capture pipeline ──────────────────────────────────────────────

  Future<void> _capturePhoto(Map<String, dynamic> field) async {
    final key = field['key']?.toString() ?? '';
    final maxP = _maxPhotosFor(field);
    final total =
        (_mediaByField[key]?.length ?? 0) + (_localPhotos[key]?.length ?? 0);
    if (total >= maxP) {
      AppToast.warning(
        context,
        'Photo limit reached',
        description: 'Maximum $maxP photo(s) for this field.',
      );
      return;
    }

    // Camera-only per D8 spec
    final xfile =
        await _picker.pickImage(source: ImageSource.camera);
    if (xfile == null || !mounted) return;

    // ── Pipeline: compress + EXIF fix + timestamp + GPS ──
    setState(() => _fieldUploading[key] = true);
    CapturedPhoto photo;
    try {
      final rawBytes = await xfile.readAsBytes();
      photo = await PhotoPipeline.process(rawBytes);
    } catch (e) {
      if (!mounted) return;
      setState(() => _fieldUploading[key] = false);
      AppToast.error(context, 'Photo processing failed.');
      return;
    }
    if (!mounted) return;
    setState(() => _fieldUploading[key] = false);

    // ── Preview: Retake / Confirm ─────────────────────────
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PhotoPreviewScreen(photo: photo)),
    );
    if (confirmed != true || !mounted) return;

    // Add to local store so thumbnail appears immediately
    setState(() {
      _localPhotos
          .putIfAbsent(key, () => [])
          .add((filePath: photo.filePath, bytes: photo.bytes));
    });

    // ── Upload (per-photo progress indicator) ─────────────
    setState(() => _fieldUploading[key] = true);
    final res = await _jobs.uploadChecklistPhoto(
      jobId: _j.id,
      fieldKey: key,
      bytes: photo.bytes,
      filename: photo.filePath.split('/').last,
    );
    if (!mounted) return;
    setState(() => _fieldUploading[key] = false);

    res.fold(
      (failure) async {
        // Persist to sync queue for background retry
        await _worker.enqueue(
          jobId: _j.id,
          fieldKey: key,
          filePath: photo.filePath,
          mediaType: 'photo',
          latitude: photo.latitude,
          longitude: photo.longitude,
          timestamp: photo.timestamp,
        );
        if (mounted) {
          AppToast.warning(
            context,
            'Photo queued',
            description: 'Will upload automatically when online.',
          );
        }
      },
      (data) {
        if (!mounted) return;
        final id = data['id'];
        final url = data['url']?.toString() ?? '';
        setState(() {
          // Promote from local-pending to uploaded
          _localPhotos[key]
              ?.removeWhere((e) => e.filePath == photo.filePath);
          _mediaByField.putIfAbsent(key, () => []).add(
                ChecklistMediaRef(
                  id: id is int ? id : int.tryParse('$id') ?? 0,
                  fieldKey: key,
                  mediaType: 'photo',
                  url: url,
                  uploadStatus: 'uploaded',
                ),
              );
        });
      },
    );
  }

  // ── D9: Signature capture modal ─────────────────────────────────────────────

  Future<void> _openSignatureModal(String key) async {
    final result = await SignatureCaptureModal.show(context);
    if (result == null || !mounted) return;

    // Show locally right away
    setState(() {
      _localSignature[key] =
          (filePath: result.filePath, bytes: result.bytes);
    });

    setState(() => _fieldUploading[key] = true);
    final res = await _jobs.uploadChecklistSignature(
      jobId: _j.id,
      fieldKey: key,
      bytes: result.bytes,
      filename: result.filePath.split('/').last,
    );
    if (!mounted) return;
    setState(() => _fieldUploading[key] = false);

    res.fold(
      (failure) async {
        await _worker.enqueue(
          jobId: _j.id,
          fieldKey: key,
          filePath: result.filePath,
          mediaType: 'signature',
        );
        if (mounted) {
          AppToast.warning(
            context,
            'Signature queued',
            description: 'Will upload automatically when online.',
          );
        }
      },
      (data) {
        if (!mounted) return;
        final id = data['id'];
        final url = data['url']?.toString() ?? '';
        setState(() {
          _localSignature[key] = null;
          _mediaByField.putIfAbsent(key, () => []).add(
                ChecklistMediaRef(
                  id: id is int ? id : int.tryParse('$id') ?? 0,
                  fieldKey: key,
                  mediaType: 'signature',
                  url: url,
                  uploadStatus: 'uploaded',
                ),
              );
        });
        AppToast.success(context, 'Signature saved');
      },
    );
  }

  // ── Submit / draft ──────────────────────────────────────────────────────────

  Map<String, dynamic> _collectFieldValues() {
    final out = <String, dynamic>{};
    for (final raw in _schema.fields) {
      if (raw is! Map) continue;
      final m = raw.cast<String, dynamic>();
      final key = m['key']?.toString() ?? '';
      if (key.isEmpty) continue;
      final type = m['type']?.toString() ?? 'text';
      switch (type) {
        case 'checkbox':
          out[key] = _checkboxValues[key] ?? false;
        case 'text':
        case 'text_area':
          out[key] = _textCtrls[key]?.text ?? '';
        case 'number':
          final t = _textCtrls[key]?.text.trim() ?? '';
          if (t.isEmpty) {
            out[key] = '';
          } else {
            final n = double.tryParse(t);
            out[key] = n ?? t;
          }
        case 'select':
          out[key] = _selectValue[key] ?? '';
        case 'multi_select':
          out[key] = _multiSelected[key]?.toList() ?? <String>[];
        case 'date_time':
          final dt = _dateTimeValue[key];
          out[key] = dt == null ? '' : dt.toUtc().toIso8601String();
        case 'photo':
        case 'signature':
          break;
        default:
          out[key] = _textCtrls[key]?.text ?? '';
      }
    }
    return out;
  }

  String? _validationError() {
    for (final raw in _schema.fields) {
      if (raw is! Map) continue;
      final m = raw.cast<String, dynamic>();
      if (m['required'] != true) continue;
      final key = m['key']?.toString() ?? '';
      if (key.isEmpty) continue;
      final type = m['type']?.toString() ?? 'text';
      final label = m['label']?.toString() ?? key;

      switch (type) {
        case 'text':
        case 'text_area':
          if ((_textCtrls[key]?.text ?? '').trim().isEmpty) {
            return '$label is required.';
          }
        case 'number':
          final t = (_textCtrls[key]?.text ?? '').trim();
          if (t.isEmpty) return '$label is required.';
          final n = double.tryParse(t);
          if (n == null) return 'Enter a valid number for $label.';
          final minV = _minDouble(m);
          final maxV = _maxDouble(m);
          if (minV != null && n < minV) return '$label must be at least $minV.';
          if (maxV != null && n > maxV) return '$label must be at most $maxV.';
        case 'select':
          if (_optionsFor(m).isEmpty) return '$label has no choices configured.';
          if ((_selectValue[key] ?? '').isEmpty) {
            return 'Choose an option for $label.';
          }
        case 'multi_select':
          if (_optionsFor(m).isEmpty) return '$label has no choices configured.';
          if ((_multiSelected[key] ?? {}).isEmpty) {
            return 'Select at least one option for $label.';
          }
        case 'date_time':
          if (_dateTimeValue[key] == null) return '$label is required.';
        case 'checkbox':
          if (!(_checkboxValues[key] ?? false)) return '$label is required.';
        case 'photo':
          final total =
              (_mediaByField[key]?.length ?? 0) +
              (_localPhotos[key]?.length ?? 0);
          if (total < 1) return 'Add at least one photo for $label.';
          if (total > _maxPhotosFor(m)) {
            return 'Too many photos for $label (max ${_maxPhotosFor(m)}).';
          }
        case 'signature':
          final hasUploaded =
              (_mediaByField[key] ?? []).any((u) => u.isSignature);
          final hasPending = _localSignature[key] != null;
          if (!hasUploaded && !hasPending) {
            return '$label signature is required.';
          }
      }
    }
    return null;
  }

  Future<void> _saveDraft() async {
    final fieldValues = _collectFieldValues();
    final online = await (_connectivity?.hasConnection ?? Future.value(true));

    if (!online) {
      // Save locally and queue for sync.
      await _cacheRepo?.saveChecklistDraft(
        jobId: _j.id,
        fieldValues: fieldValues,
        serverUpdatedAt:
            widget.jobDetail.checklistResponse?.updatedAt.toIso8601String(),
        status: 'queued',
        checklistStatus: 'draft',
      );
      _notifySyncController();
      if (!mounted) return;
      AppToast.success(
        context,
        'Draft saved locally',
        description: 'Will sync automatically when back online.',
      );
      Navigator.of(context).pop(false);
      return;
    }

    setState(() => _submitting = true);
    final res = await _jobs.postJobChecklist(
      jobId: _j.id,
      fieldValues: fieldValues,
      status: 'draft',
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    res.fold(
      (f) {
        if (!mounted) return;
        // Persist locally so work isn't lost on server error.
        unawaited(_cacheRepo?.saveChecklistDraft(
          jobId: _j.id,
          fieldValues: fieldValues,
          serverUpdatedAt:
              widget.jobDetail.checklistResponse?.updatedAt.toIso8601String(),
          status: 'queued',
          checklistStatus: 'draft',
        ));
        _notifySyncController();
        AppToast.warning(
          context,
          'Saved locally',
          description: 'Could not reach server. Will retry when online.',
        );
        Navigator.of(context).pop(false);
      },
      (_) {
        if (!mounted) return;
        // Clean up any draft now that server has the data.
        unawaited(_cacheRepo?.deleteChecklistDraft(_j.id));
        AppToast.success(context, 'Draft saved');
        // Pop with true so the parent reloads the job detail — the server now
        // holds the saved field values and the parent's checklistResponse needs
        // to be refreshed so the form pre-fills correctly on next open.
        Navigator.of(context).pop(true);
      },
    );
  }

  Future<void> _submit() async {
    final err = _validationError();
    if (err != null) {
      AppToast.warning(context, 'Checklist incomplete', description: err);
      return;
    }

    // Check connectivity first — signature uploads need a network connection.
    // If offline, queue everything and skip the upload loop entirely.
    final online = await (_connectivity?.hasConnection ?? Future.value(true));

    if (!online) {
      // Queue any locally-captured signatures through the existing sync queue
      // so they will be uploaded with retry logic when back online.
      for (final raw in _schema.fields) {
        if (raw is! Map) continue;
        final m = raw.cast<String, dynamic>();
        if (m['type']?.toString() != 'signature') continue;
        final key = m['key']?.toString() ?? '';
        final local = _localSignature[key];
        if (local == null) continue;
        unawaited(_worker.enqueue(
          jobId: _j.id,
          fieldKey: key,
          mediaType: 'signature',
          filePath: local.filePath,
        ));
      }

      final fieldValues = _collectFieldValues();
      await _cacheRepo?.saveChecklistDraft(
        jobId: _j.id,
        fieldValues: fieldValues,
        serverUpdatedAt:
            widget.jobDetail.checklistResponse?.updatedAt.toIso8601String(),
        status: 'queued',
        checklistStatus: 'submitted',
      );
      // Optimistically update the local status so the UI shows "completed".
      await _cacheRepo?.updateCachedJobStatus(_j.id, 'completed');
      _notifySyncController();
      if (!mounted) return;
      AppToast.success(
        context,
        'Checklist saved locally',
        description: 'Submission will complete when back online.',
      );
      Navigator.of(context).pop(true);
      return;
    }

    // Online path — upload pending signatures first, then post the checklist.
    for (final raw in _schema.fields) {
      if (raw is! Map) continue;
      final m = raw.cast<String, dynamic>();
      if (m['type']?.toString() != 'signature') continue;
      final key = m['key']?.toString() ?? '';
      final local = _localSignature[key];
      if (local == null) continue;

      setState(() => _fieldUploading[key] = true);
      final up = await _jobs.uploadChecklistSignature(
        jobId: _j.id,
        fieldKey: key,
        bytes: local.bytes,
        filename: local.filePath.split('/').last,
      );
      if (!mounted) return;
      setState(() => _fieldUploading[key] = false);

      final stop = up.fold(
        (f) {
          if (mounted) AppToast.error(context, f.message);
          return true;
        },
        (data) {
          final id = data['id'];
          final url = data['url']?.toString() ?? '';
          _localSignature[key] = null;
          _mediaByField.putIfAbsent(key, () => []).add(
                ChecklistMediaRef(
                  id: id is int ? id : int.tryParse('$id') ?? 0,
                  fieldKey: key,
                  mediaType: 'signature',
                  url: url,
                  uploadStatus: 'uploaded',
                ),
              );
          return false;
        },
      );
      if (stop) return;
    }

    // Collect field values after signature uploads are reflected in state.
    final fieldValues = _collectFieldValues();

    setState(() => _submitting = true);
    final res = await _jobs.postJobChecklist(
      jobId: _j.id,
      fieldValues: fieldValues,
      status: 'submitted',
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    res.fold(
      (f) {
        if (!mounted) return;
        unawaited(_cacheRepo?.saveChecklistDraft(
          jobId: _j.id,
          fieldValues: fieldValues,
          serverUpdatedAt:
              widget.jobDetail.checklistResponse?.updatedAt.toIso8601String(),
          status: 'queued',
          checklistStatus: 'submitted',
        ));
        _notifySyncController();
        AppToast.warning(
          context,
          'Saved locally',
          description: 'Could not reach server. Will retry when online.',
        );
        Navigator.of(context).pop(false);
      },
      (_) {
        if (!mounted) return;
        unawaited(_cacheRepo?.deleteChecklistDraft(_j.id));
        AppToast.success(
          context,
          'Job complete',
          description: 'The job is marked complete.',
        );
        Navigator.of(context).pop(true);
      },
    );
  }

  /// Nudges [SyncStatusController] to re-count pending items.
  void _notifySyncController() {
    try {
      Get.find<SyncStatusController>().refreshCount();
    } catch (_) {}
  }

  // ── Field tiles ─────────────────────────────────────────────────────────────

  Widget _label(String text) => Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppPallete.greyColor,
        ),
      );

  Widget _fieldTile(Map<String, dynamic> m) {
    final key = m['key']?.toString() ?? '';
    final type = m['type']?.toString() ?? 'text';
    final label = m['label']?.toString() ?? key;
    final required = m['required'] == true;
    final star = required ? ' *' : '';

    switch (type) {
      case 'text':
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('$label$star'),
              spaceH6,
              TextField(
                controller: _textCtrls[key],
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppPallete.cloudwhite,
                  border:
                      OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                style: GoogleFonts.plusJakartaSans(fontSize: 15),
              ),
            ],
          ),
        );

      case 'text_area':
        final maxLen = _maxLengthFor(m);
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('$label$star'),
              spaceH6,
              TextField(
                controller: _textCtrls[key],
                minLines: 3,
                maxLines: 8,
                maxLength: maxLen,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppPallete.cloudwhite,
                  border:
                      OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                style: GoogleFonts.plusJakartaSans(fontSize: 15),
              ),
            ],
          ),
        );

      case 'number':
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('$label$star'),
              spaceH6,
              TextField(
                controller: _textCtrls[key],
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true, signed: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.\-]')),
                ],
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppPallete.cloudwhite,
                  border:
                      OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  hintText: _numberHint(m),
                ),
                style: GoogleFonts.plusJakartaSans(fontSize: 15),
              ),
            ],
          ),
        );

      case 'select':
        final opts = _optionsFor(m);
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('$label$star'),
              spaceH6,
              if (opts.isEmpty)
                Text('No options configured for this field.',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, color: AppPallete.greyColor))
              else
                DropdownButtonFormField<String>(
                  value: _selectValue[key] != null &&
                          opts.contains(_selectValue[key])
                      ? _selectValue[key]
                      : null,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppPallete.cloudwhite,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                  ),
                  hint: Text('Select…',
                      style: GoogleFonts.plusJakartaSans(
                          color: AppPallete.greyColor)),
                  isExpanded: true,
                  items: opts
                      .map((o) => DropdownMenuItem<String>(
                            value: o,
                            child: Text(o,
                                style:
                                    GoogleFonts.plusJakartaSans(fontSize: 15)),
                          ))
                      .toList(),
                  onChanged: _anyBusy
                      ? null
                      : (v) {
                          setState(() => _selectValue[key] = v);
                          _scheduleAutoSave();
                        },
                ),
            ],
          ),
        );

      case 'multi_select':
        final opts = _optionsFor(m);
        final sel = _multiSelected[key] ?? {};
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('$label$star'),
              spaceH8,
              if (opts.isEmpty)
                Text('No options configured for this field.',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, color: AppPallete.greyColor))
              else
                ...opts.map(
                  (o) => CheckboxListTile(
                    value: sel.contains(o),
                    onChanged: _anyBusy
                        ? null
                        : (checked) {
                            setState(() {
                              _multiSelected.putIfAbsent(key, () => {});
                              if (checked == true) {
                                _multiSelected[key]!.add(o);
                              } else {
                                _multiSelected[key]!.remove(o);
                              }
                            });
                            _scheduleAutoSave();
                          },
                    title: Text(o,
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w500, fontSize: 15)),
                    activeColor: AppPallete.cypress,
                    checkColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ),
            ],
          ),
        );

      case 'date_time':
        final dt = _dateTimeValue[key];
        final fmt = DateFormat.yMMMd().add_jm();
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('$label$star'),
              spaceH6,
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _anyBusy ? null : () => _pickDateTime(key),
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppPallete.cloudwhite,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      suffixIcon: const Icon(Icons.event_rounded,
                          color: AppPallete.cypress),
                    ),
                    child: Text(
                      dt == null ? 'Tap to choose date & time' : fmt.format(dt),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        color: dt == null
                            ? AppPallete.greyColor
                            : AppPallete.black,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

      case 'checkbox':
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: CheckboxListTile(
            value: _checkboxValues[key] ?? false,
            onChanged: (v) {
              setState(() => _checkboxValues[key] = v ?? false);
              _scheduleAutoSave();
            },
            title: Text('$label$star',
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w600, fontSize: 15)),
            activeColor: AppPallete.cypress,
            checkColor: Colors.white,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
          ),
        );

      // ── D8: Photo ──────────────────────────────────────────────────────────
      case 'photo':
        final uploaded = _mediaByField[key] ?? [];
        final localList = _localPhotos[key] ?? [];
        final maxP = _maxPhotosFor(m);
        final total = uploaded.length + localList.length;
        final uploading = _fieldUploading[key] == true;

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('$label$star'),
              spaceH8,
              // Thumbnail strip
              if (total > 0)
                SizedBox(
                  height: 88,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      // Uploaded photos
                      ...uploaded.map((u) => _photoThumb(
                            key: u.url,
                            child: u.displayUrl.isNotEmpty
                                ? Image.network(u.displayUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => _brokenImg())
                                : _brokenImg(),
                          )),
                      // Locally-pending photos
                      ...localList.map((lm) => _photoThumb(
                            key: lm.filePath,
                            badge: _PendingBadge(uploading: uploading),
                            child: Image.memory(lm.bytes, fit: BoxFit.cover),
                          )),
                    ],
                  ),
                ),
              // Per-photo upload progress
              if (uploading)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: LinearProgressIndicator(
                    color: AppPallete.cypress,
                    backgroundColor: AppPallete.softjade,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              if (total < maxP)
                TextButton.icon(
                  onPressed:
                      (_anyBusy) ? null : () => _capturePhoto(m),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Take photo'),
                ),
              Text(
                '$total/$maxP photos',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12, color: AppPallete.greyColor),
              ),
            ],
          ),
        );

      // ── D9: Signature ──────────────────────────────────────────────────────
      case 'signature':
        final uploadedSig =
            (_mediaByField[key] ?? []).where((x) => x.isSignature).toList();
        final localSig = _localSignature[key];
        final uploading = _fieldUploading[key] == true;
        final hasSig = uploadedSig.isNotEmpty || localSig != null;

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('$label$star'),
              spaceH8,
              if (hasSig) ...[
                // Preview of signature (local bytes or remote URL)
                Container(
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppPallete.softjade),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: localSig != null
                        ? Image.memory(localSig.bytes, fit: BoxFit.contain)
                        : Image.network(
                            uploadedSig.last.displayUrl,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.broken_image),
                          ),
                  ),
                ),
                spaceH8,
                if (uploading)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: LinearProgressIndicator(
                      color: AppPallete.cypress,
                      backgroundColor: AppPallete.softjade,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                Row(
                  children: [
                    if (uploadedSig.isNotEmpty)
                      Row(
                        children: [
                          const Icon(Icons.check_circle_outline,
                              size: 16, color: AppPallete.cypress),
                          spaceW8,
                          Text(
                            'Signature on file',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                color: AppPallete.cypress,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed:
                          _anyBusy ? null : () => _openSignatureModal(key),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Re-sign'),
                    ),
                  ],
                ),
              ] else ...[
                GestureDetector(
                  onTap: _anyBusy ? null : () => _openSignatureModal(key),
                  child: Container(
                    height: 120,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F8F5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppPallete.fieldpulseGrey,
                          style: BorderStyle.solid),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.draw_outlined,
                              color: AppPallete.greyColor, size: 28),
                          spaceH6,
                          Text(
                            'Tap to sign',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 14, color: AppPallete.greyColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );

      default:
        return const SizedBox.shrink();
    }
  }

  // ── Thumbnail helpers ───────────────────────────────────────────────────────

  Widget _photoThumb({
    required String key,
    required Widget child,
    Widget? badge,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 88,
          height: 88,
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              if (badge != null)
                Positioned(bottom: 4, right: 4, child: badge),
            ],
          ),
        ),
      ),
    );
  }

  Widget _brokenImg() => Container(
        color: AppPallete.fieldpulseGrey,
        child: const Icon(Icons.broken_image, color: Colors.white54),
      );

  // ── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    if (_loadingDraft) {
      return Material(
        color: AppPallete.scaffoldBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(48),
            child: CircularProgressIndicator(color: AppPallete.cypress),
          ),
        ),
      );
    }

    return Material(
      color: AppPallete.scaffoldBg,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppPallete.fieldpulseGrey,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Checklist · ${_schema.jobType} v${_schema.version}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  color: AppPallete.cypress,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                ListView(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottom),
                  children: [
                    Text(
                      _j.customerName,
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    spaceH16,
                    ..._schema.fields.map((raw) {
                      if (raw is Map<String, dynamic>) return _fieldTile(raw);
                      if (raw is Map) {
                        return _fieldTile(raw.cast<String, dynamic>());
                      }
                      return const SizedBox.shrink();
                    }),
                    spaceH20,
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _anyBusy ? null : _saveDraft,
                            child: Text(
                              'Save draft',
                              style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        spaceW12,
                        Expanded(
                          child: ElevatedButton(
                            style: AppTheme.primaryCtaElevated,
                            onPressed: _anyBusy ? null : _submit,
                            child: Text(
                              'Submit & complete job',
                              style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8 + bottom),
                  ],
                ),
                if (_submitting)
                  const Positioned.fill(
                    child: ColoredBox(
                      color: Color(0x33000000),
                      child: Center(
                        child: CircularProgressIndicator(
                            color: AppPallete.cypress),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Pending upload badge ─────────────────────────────────────────────────────

class _PendingBadge extends StatelessWidget {
  const _PendingBadge({required this.uploading});
  final bool uploading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(12),
      ),
      child: uploading
          ? const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.cloud_upload_outlined,
              size: 14, color: Colors.white70),
    );
  }
}
