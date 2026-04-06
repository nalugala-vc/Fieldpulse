import 'package:flutter_test/flutter_test.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';

void main() {
  // ── JobSummary.fromJson ─────────────────────────────────────────────────────

  group('JobSummary.fromJson', () {
    final validJson = {
      'id': 42,
      'customer_name': 'Acme Ltd',
      'customer_phone': '+254700000001',
      'address': '99 Mombasa Rd',
      'description': 'Install panel',
      'notes': 'Bring ladders',
      'status': 'in_progress',
      'scheduled_start': '2025-06-01T09:00:00Z',
      'scheduled_end': '2025-06-01T17:00:00Z',
      'assigned_technician_id': 7,
      'assigned_technician_name': 'Jane Doe',
      'checklist_schema_id': 3,
      'latitude': '-1.2921',
      'longitude': '36.8219',
    };

    test('parses all fields from valid JSON', () {
      final s = JobSummary.fromJson(validJson);
      expect(s.id, 42);
      expect(s.customerName, 'Acme Ltd');
      expect(s.customerPhone, '+254700000001');
      expect(s.address, '99 Mombasa Rd');
      expect(s.description, 'Install panel');
      expect(s.notes, 'Bring ladders');
      expect(s.status, 'in_progress');
      expect(s.assignedTechnicianId, 7);
      expect(s.assignedTechnicianName, 'Jane Doe');
      expect(s.checklistSchemaId, 3);
      expect(s.latitude, closeTo(-1.2921, 0.0001));
      expect(s.longitude, closeTo(36.8219, 0.0001));
    });

    test('defaults missing optional fields to null', () {
      final s = JobSummary.fromJson({
        'id': 1,
        'status': 'pending',
        'scheduled_start': '2025-01-01T00:00:00Z',
        'scheduled_end': '2025-01-01T08:00:00Z',
      });
      expect(s.assignedTechnicianId, isNull);
      expect(s.assignedTechnicianName, isNull);
      expect(s.checklistSchemaId, isNull);
      expect(s.latitude, isNull);
      expect(s.longitude, isNull);
      expect(s.customerName, '');
      expect(s.status, 'pending');
    });

    test('treats blank assigned_technician_name as null', () {
      final s = JobSummary.fromJson({
        ...validJson,
        'assigned_technician_name': '   ',
      });
      expect(s.assignedTechnicianName, isNull);
    });

    test('defaults status to pending when missing', () {
      final s = JobSummary.fromJson({
        'id': 5,
        'scheduled_start': '2025-01-01T00:00:00Z',
        'scheduled_end': '2025-01-01T08:00:00Z',
      });
      expect(s.status, 'pending');
    });
  });

  // ── JobDetail.fromJson ──────────────────────────────────────────────────────

  group('JobDetail.fromJson', () {
    final baseJson = {
      'id': 10,
      'status': 'in_progress',
      'scheduled_start': '2025-06-01T09:00:00Z',
      'scheduled_end': '2025-06-01T17:00:00Z',
    };

    test('parses with no schema or response', () {
      final d = JobDetail.fromJson(baseJson);
      expect(d.summary.id, 10);
      expect(d.checklistSchema, isNull);
      expect(d.checklistResponse, isNull);
    });

    test('parses embedded checklist schema', () {
      final d = JobDetail.fromJson({
        ...baseJson,
        'checklist_schema': {
          'id': 3,
          'job_type': 'Electrical',
          'version': 2,
          'fields': [
            {'key': 'notes', 'type': 'text'}
          ],
          'created_at': '2025-01-01T00:00:00Z',
        },
      });
      expect(d.checklistSchema, isNotNull);
      expect(d.checklistSchema!.jobType, 'Electrical');
      expect(d.checklistSchema!.version, 2);
      expect(d.checklistSchema!.fields, hasLength(1));
    });

    test('parses embedded checklist response with media uploads', () {
      final d = JobDetail.fromJson({
        ...baseJson,
        'checklist_response': {
          'id': 99,
          'technician': 7,
          'field_values': {'notes': 'done'},
          'status': 'submitted',
          'submitted_at': '2025-06-01T15:00:00Z',
          'created_at': '2025-06-01T10:00:00Z',
          'updated_at': '2025-06-01T15:00:00Z',
          'media_uploads': [
            {
              'id': 1,
              'field_key': 'photo',
              'media_type': 'photo',
              'url': 'http://server/photo.jpg',
              'upload_status': 'uploaded',
            }
          ],
        },
      });
      final cr = d.checklistResponse!;
      expect(cr.status, 'submitted');
      expect(cr.fieldValues['notes'], 'done');
      expect(cr.mediaUploads, hasLength(1));
      expect(cr.mediaUploads.first.fieldKey, 'photo');
    });

    test('isPending is true for pending status', () {
      final d = JobDetail.fromJson({...baseJson, 'status': 'pending'});
      expect(d.isPending, isTrue);
    });

    test('isPending is false for in_progress', () {
      final d = JobDetail.fromJson({...baseJson, 'status': 'in_progress'});
      expect(d.isPending, isFalse);
    });
  });

  // ── ChecklistMediaRef ───────────────────────────────────────────────────────

  group('ChecklistMediaRef', () {
    test('isSignature / isPhoto getters are mutually exclusive', () {
      const sig = ChecklistMediaRef(
        id: 1,
        fieldKey: 'sig',
        mediaType: 'signature',
        url: '',
        uploadStatus: 'uploaded',
      );
      const photo = ChecklistMediaRef(
        id: 2,
        fieldKey: 'pic',
        mediaType: 'photo',
        url: '',
        uploadStatus: 'uploaded',
      );
      expect(sig.isSignature, isTrue);
      expect(sig.isPhoto, isFalse);
      expect(photo.isPhoto, isTrue);
      expect(photo.isSignature, isFalse);
    });

    test('fromJson parses capturedAt correctly', () {
      final m = ChecklistMediaRef.fromJson({
        'id': 3,
        'field_key': 'photo1',
        'media_type': 'photo',
        'url': 'http://example.com/img.jpg',
        'upload_status': 'uploaded',
        'captured_at': '2025-06-01T12:00:00Z',
      });
      expect(m.capturedAt, isNotNull);
      expect(m.capturedAt!.year, 2025);
    });

    test('fromJson tolerates missing capturedAt', () {
      final m = ChecklistMediaRef.fromJson({
        'id': 4,
        'field_key': 'x',
        'media_type': 'photo',
        'url': '',
        'upload_status': 'pending',
      });
      expect(m.capturedAt, isNull);
    });
  });
}
