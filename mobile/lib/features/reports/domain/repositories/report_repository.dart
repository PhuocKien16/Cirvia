import '../models/report_model.dart';
import '../models/report_reason.dart';
import '../models/report_target_type.dart';

abstract class ReportRepository {
  Future<ReportModel> submitReport({
    required ReportTargetType targetType,
    required int targetId,
    required ReportReason reason,
    String? detail,
  });
}

