import 'package:fieldpulse/core/utils/json_parse.dart';

class JobSummary {
  const JobSummary({
    required this.id,
    required this.customerName,
    required this.customerPhone,
    required this.address,
    required this.description,
    required this.notes,
    required this.status,
    required this.scheduledStart,
    required this.scheduledEnd,
    this.assignedTechnicianId,
    this.checklistSchemaId,
  });

  final int id;
  final String customerName;
  final String customerPhone;
  final String address;
  final String description;
  final String notes;
  final String status;
  final DateTime scheduledStart;
  final DateTime scheduledEnd;
  final int? assignedTechnicianId;
  final int? checklistSchemaId;

  factory JobSummary.fromJson(Map<String, dynamic> json) {
    return JobSummary(
      id: jsonInt(json['id']),
      customerName: json['customer_name']?.toString() ?? '',
      customerPhone: json['customer_phone']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      notes: json['notes']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      scheduledStart: jsonDateTime(json['scheduled_start']?.toString()),
      scheduledEnd: jsonDateTime(json['scheduled_end']?.toString()),
      assignedTechnicianId: json['assigned_technician_id'] == null
          ? null
          : jsonInt(json['assigned_technician_id']),
      checklistSchemaId: json['checklist_schema_id'] == null
          ? null
          : jsonInt(json['checklist_schema_id']),
    );
  }
}

class ChecklistSchemaRef {
  const ChecklistSchemaRef({
    required this.id,
    required this.jobType,
    required this.version,
    required this.fields,
    required this.createdAt,
  });

  final int id;
  final String jobType;
  final int version;
  final List<dynamic> fields;
  final DateTime createdAt;

  factory ChecklistSchemaRef.fromJson(Map<String, dynamic> json) {
    return ChecklistSchemaRef(
      id: jsonInt(json['id']),
      jobType: json['job_type']?.toString() ?? '',
      version: jsonInt(json['version'] ?? 1),
      fields: (json['fields'] as List<dynamic>?) ?? const [],
      createdAt: jsonDateTime(json['created_at']?.toString()),
    );
  }
}

class ChecklistResponseRef {
  const ChecklistResponseRef({
    required this.id,
    required this.technicianId,
    required this.fieldValues,
    required this.status,
    this.submittedAt,
    this.syncedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int technicianId;
  final Map<String, dynamic> fieldValues;
  final String status;
  final DateTime? submittedAt;
  final DateTime? syncedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory ChecklistResponseRef.fromJson(Map<String, dynamic> json) {
    return ChecklistResponseRef(
      id: jsonInt(json['id']),
      technicianId: jsonInt(json['technician']),
      fieldValues: Map<String, dynamic>.from(
        (json['field_values'] as Map?)?.cast<String, dynamic>() ?? {},
      ),
      status: json['status']?.toString() ?? 'draft',
      submittedAt: json['submitted_at'] != null
          ? DateTime.tryParse(json['submitted_at'].toString())
          : null,
      syncedAt: json['synced_at'] != null
          ? DateTime.tryParse(json['synced_at'].toString())
          : null,
      createdAt: jsonDateTime(json['created_at']?.toString()),
      updatedAt: jsonDateTime(json['updated_at']?.toString()),
    );
  }
}

class JobDetail {
  const JobDetail({
    required this.summary,
    this.checklistSchema,
    this.checklistResponse,
  });

  final JobSummary summary;
  final ChecklistSchemaRef? checklistSchema;
  final ChecklistResponseRef? checklistResponse;

  factory JobDetail.fromJson(Map<String, dynamic> json) {
    final schemaJson = json['checklist_schema'];
    final responseJson = json['checklist_response'];
    return JobDetail(
      summary: JobSummary.fromJson(json),
      checklistSchema: schemaJson is Map<String, dynamic>
          ? ChecklistSchemaRef.fromJson(schemaJson)
          : null,
      checklistResponse: responseJson is Map<String, dynamic>
          ? ChecklistResponseRef.fromJson(responseJson)
          : null,
    );
  }

  bool get isPending => summary.status == 'pending';
}
