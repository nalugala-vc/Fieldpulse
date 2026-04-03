import 'package:fieldpulse/core/utils/json_parse.dart';

class ChecklistSchemaModel {
  const ChecklistSchemaModel({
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

  String get label => '$jobType v$version';

  factory ChecklistSchemaModel.fromJson(Map<String, dynamic> json) {
    return ChecklistSchemaModel(
      id: jsonInt(json['id']),
      jobType: json['job_type']?.toString() ?? '',
      version: jsonInt(json['version'] ?? 1),
      fields: (json['fields'] as List<dynamic>?) ?? const [],
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}
