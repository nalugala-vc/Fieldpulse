// ignore_for_file: avoid_redundant_argument_values
import 'package:fieldpulse/core/jobs/models/job_models.dart';

/// Shared helpers for building model instances in tests.
/// Default values are intentionally minimal; override what each test needs.

JobSummary makeJobSummary({
  int id = 1,
  String customerName = 'Acme Corp',
  String status = 'pending',
  String? address,
  double? latitude,
  double? longitude,
  int? checklistSchemaId,
  int? assignedTechnicianId,
}) =>
    JobSummary(
      id: id,
      customerName: customerName,
      customerPhone: '+1234567890',
      address: address ?? '42 Offline Lane',
      description: 'Fix the widget',
      notes: '',
      status: status,
      scheduledStart: DateTime(2025, 6, 1, 9, 0),
      scheduledEnd: DateTime(2025, 6, 1, 17, 0),
      assignedTechnicianId: assignedTechnicianId,
      checklistSchemaId: checklistSchemaId,
      latitude: latitude,
      longitude: longitude,
    );

ChecklistSchemaRef makeSchema({int id = 10, String jobType = 'Electrical'}) =>
    ChecklistSchemaRef(
      id: id,
      jobType: jobType,
      version: 1,
      fields: const [
        {'key': 'notes', 'type': 'text', 'label': 'Notes'},
        {'key': 'passed', 'type': 'checkbox', 'label': 'All checks passed'},
      ],
      createdAt: DateTime(2025, 1, 1),
    );

ChecklistResponseRef makeChecklistResponse({
  int id = 100,
  Map<String, dynamic>? fieldValues,
  String status = 'draft',
  DateTime? updatedAt,
}) =>
    ChecklistResponseRef(
      id: id,
      technicianId: 5,
      fieldValues: fieldValues ?? const {'notes': 'Looks good', 'passed': true},
      status: status,
      createdAt: DateTime(2025, 6, 1, 10),
      updatedAt: updatedAt ?? DateTime(2025, 6, 1, 10),
    );

JobDetail makeJobDetail({
  int id = 1,
  String status = 'pending',
  ChecklistSchemaRef? schema,
  ChecklistResponseRef? response,
}) =>
    JobDetail(
      summary: makeJobSummary(id: id, status: status),
      checklistSchema: schema,
      checklistResponse: response,
    );
