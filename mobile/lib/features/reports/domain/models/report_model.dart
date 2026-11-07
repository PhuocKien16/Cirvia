import 'report_reason.dart';
import 'report_target_type.dart';

class ReportModel {
  final int id;
  final int reporterId;
  final String reporterDisplayName;
  final ReportTargetType targetType;
  final int targetId;
  final String? targetSnippet;
  final int? targetAuthorId;
  final String? targetAuthorDisplayName;
  final ReportReason reason;
  final String? detail;
  final String state;
  final DateTime createdAt;

  const ReportModel({
    required this.id,
    required this.reporterId,
    required this.reporterDisplayName,
    required this.targetType,
    required this.targetId,
    this.targetSnippet,
    this.targetAuthorId,
    this.targetAuthorDisplayName,
    required this.reason,
    this.detail,
    required this.state,
    required this.createdAt,
  });
}

