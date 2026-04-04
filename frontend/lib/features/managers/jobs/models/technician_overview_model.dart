import 'package:fieldpulse/core/utils/json_parse.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';

/// Technician row with assigned job counts (manager team overview).
class TechnicianOverviewModel {
  TechnicianOverviewModel({
    required this.technician,
    required this.pendingJobCount,
    required this.inProgressJobCount,
    required this.completedJobCount,
    int? cancelledJobCount,
  }) : _cancelledJobCount = cancelledJobCount;

  final TechnicianModel technician;
  final int pendingJobCount;
  final int inProgressJobCount;
  final int completedJobCount;

  /// Nullable storage so hot reload / older payloads do not surface as a null `int` crash.
  final int? _cancelledJobCount;

  int get cancelledJobCount => _cancelledJobCount ?? 0;

  factory TechnicianOverviewModel.fromJson(Map<String, dynamic> json) {
    final nested = json['technician'];
    final Map<String, dynamic> techSource;
    if (nested is Map<String, dynamic>) {
      techSource = Map<String, dynamic>.from(nested);
      if (!techSource.containsKey('is_active') && json.containsKey('is_active')) {
        techSource['is_active'] = json['is_active'];
      }
    } else {
      techSource = json;
    }
    return TechnicianOverviewModel(
      technician: TechnicianModel.fromJson(techSource),
      pendingJobCount: jsonInt(json['pending_job_count'] ?? 0),
      inProgressJobCount: jsonInt(json['in_progress_job_count'] ?? 0),
      completedJobCount: jsonInt(json['completed_job_count'] ?? 0),
      cancelledJobCount: _optionalInt(json['cancelled_job_count']),
    );
  }

  /// Wraps a plain technician row when the API returns [TechnicianModel] only.
  factory TechnicianOverviewModel.fromTechnician(TechnicianModel t) {
    return TechnicianOverviewModel(
      technician: t,
      pendingJobCount: 0,
      inProgressJobCount: 0,
      completedJobCount: 0,
      cancelledJobCount: 0,
    );
  }

  static int? _optionalInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString().trim());
  }
}
