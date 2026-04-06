import 'package:flutter_test/flutter_test.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';

void main() {
  // ── ChecklistDraft.fromJson ─────────────────────────────────────────────────

  group('ChecklistDraft.fromJson', () {
    final fullJson = {
      'job_id': 7,
      'field_values': {'notes': 'All done', 'passed': true},
      'server_updated_at': '2025-06-01T10:00:00Z',
      'local_updated_at': '2025-06-01T12:00:00Z',
      'status': 'queued',
      'checklist_status': 'submitted',
    };

    test('deserialises all fields correctly', () {
      final d = ChecklistDraft.fromJson(fullJson);
      expect(d.jobId, 7);
      expect(d.fieldValues['notes'], 'All done');
      expect(d.fieldValues['passed'], isTrue);
      expect(d.serverUpdatedAt, '2025-06-01T10:00:00Z');
      expect(d.status, 'queued');
      expect(d.checklistStatus, 'submitted');
    });

    test('defaults status to "draft" when missing', () {
      final d = ChecklistDraft.fromJson({
        'job_id': 1,
        'field_values': {},
        'local_updated_at': '2025-01-01T00:00:00Z',
      });
      expect(d.status, 'draft');
    });

    test('defaults checklistStatus to "draft" when missing', () {
      final d = ChecklistDraft.fromJson({
        'job_id': 2,
        'field_values': {},
        'local_updated_at': '2025-01-01T00:00:00Z',
        'status': 'queued',
        // checklist_status intentionally absent
      });
      expect(d.checklistStatus, 'draft');
    });

    test('handles null serverUpdatedAt', () {
      final d = ChecklistDraft.fromJson({
        'job_id': 3,
        'field_values': {},
        'local_updated_at': '2025-01-01T00:00:00Z',
      });
      expect(d.serverUpdatedAt, isNull);
    });

    test('localUpdatedAt falls back to DateTime.now() on bad ISO string', () {
      final before = DateTime.now();
      final d = ChecklistDraft.fromJson({
        'job_id': 4,
        'field_values': {},
        'local_updated_at': 'not-a-date',
      });
      expect(d.localUpdatedAt.isAfter(before.subtract(const Duration(seconds: 1))),
          isTrue);
    });
  });

  // ── Computed getters ────────────────────────────────────────────────────────

  group('ChecklistDraft lifecycle getters', () {
    ChecklistDraft make(String status, {String checklistStatus = 'draft'}) =>
        ChecklistDraft(
          jobId: 1,
          fieldValues: const {},
          localUpdatedAt: DateTime(2025),
          status: status,
          checklistStatus: checklistStatus,
        );

    test('isDraft is true only for status "draft"', () {
      expect(make('draft').isDraft, isTrue);
      expect(make('queued').isDraft, isFalse);
      expect(make('conflict').isDraft, isFalse);
    });

    test('isQueued is true only for status "queued"', () {
      expect(make('queued').isQueued, isTrue);
      expect(make('draft').isQueued, isFalse);
    });

    test('isConflict is true only for status "conflict"', () {
      expect(make('conflict').isConflict, isTrue);
      expect(make('queued').isConflict, isFalse);
    });

    test('isSubmission is true only when checklistStatus is "submitted"', () {
      expect(make('queued', checklistStatus: 'submitted').isSubmission, isTrue);
      expect(make('queued', checklistStatus: 'draft').isSubmission, isFalse);
    });
  });

  // ── copyWith ─────────────────────────────────────────────────────────────────

  group('ChecklistDraft.copyWith', () {
    final original = ChecklistDraft(
      jobId: 10,
      fieldValues: const {'k': 'v'},
      localUpdatedAt: DateTime.fromMillisecondsSinceEpoch(0),
      serverUpdatedAt: 'ts',
      status: 'queued',
      checklistStatus: 'submitted',
    );

    test('changes only the specified status', () {
      final copy = original.copyWith(status: 'conflict');
      expect(copy.status, 'conflict');
      expect(copy.jobId, original.jobId);
      expect(copy.fieldValues, original.fieldValues);
      expect(copy.checklistStatus, original.checklistStatus);
    });

    test('changes only the specified checklistStatus', () {
      final copy = original.copyWith(checklistStatus: 'draft');
      expect(copy.checklistStatus, 'draft');
      expect(copy.status, original.status);
    });

    test('changes only the specified fieldValues', () {
      final copy = original.copyWith(fieldValues: {'k': 'new'});
      expect(copy.fieldValues['k'], 'new');
      expect(copy.status, original.status);
      expect(copy.checklistStatus, original.checklistStatus);
    });

    test('null arguments leave fields unchanged', () {
      final copy = original.copyWith();
      expect(copy.status, original.status);
      expect(copy.checklistStatus, original.checklistStatus);
      expect(copy.fieldValues, original.fieldValues);
    });
  });
}
