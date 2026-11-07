import '../../domain/models/report_model.dart';
import '../../domain/models/report_reason.dart';
import '../../domain/models/report_target_type.dart';
import '../dto/report_dto.dart';

class ReportMapper {
  static ReportModel toDomain(ReportDto dto) {
    return ReportModel(
      id: dto.id,
      reporterId: dto.reporterId,
      reporterDisplayName: dto.reporterDisplayName,
      targetType: ReportTargetTypeExtension.fromString(dto.targetType),
      targetId: dto.targetId,
      targetSnippet: dto.targetSnippet,
      targetAuthorId: dto.targetAuthorId,
      targetAuthorDisplayName: dto.targetAuthorDisplayName,
      reason: ReportReasonExtension.fromString(dto.reason),
      detail: dto.detail,
      state: dto.state,
      createdAt: DateTime.tryParse(dto.createdAt) ?? DateTime.now(),
    );
  }
}

