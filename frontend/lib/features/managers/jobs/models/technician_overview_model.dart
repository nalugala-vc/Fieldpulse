import 'package:fieldpulse/core/utils/json_parse.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';

/// Technician row with assigned job counts (manager team overview).
class TechnicianOverviewModel {
  const TechnicianOverviewModel({
    required this.technician,
    required this.pendingJobCount,
    required this.inProgressJobCount,
    required this.completedJobCount,
  });

  final TechnicianModel technician;
  final int pendingJobCount;
  final int inProgressJobCount;
  final int completedJobCount;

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
    );
  }

  /// Wraps a plain technician row when the API returns [TechnicianModel] only.
  factory TechnicianOverviewModel.fromTechnician(TechnicianModel t) {
    return TechnicianOverviewModel(
      technician: t,
      pendingJobCount: 0,
      inProgressJobCount: 0,
      completedJobCount: 0,
    );
  }
}
