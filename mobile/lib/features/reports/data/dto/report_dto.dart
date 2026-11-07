class ReportDto {
  final int id;
  final int reporterId;
  final String reporterDisplayName;
  final String targetType;
  final int targetId;
  final String? targetSnippet;
  final int? targetAuthorId;
  final String? targetAuthorDisplayName;
  final String reason;
  final String? detail;
  final String state;
  final String createdAt;

  ReportDto({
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

  factory ReportDto.fromJson(Map<String, dynamic> json) {
    return ReportDto(
      id: json['id'] as int,
      reporterId: json['reporterId'] as int,
      reporterDisplayName: json['reporterDisplayName'] as String? ?? '',
      targetType: json['targetType'] as String,
      targetId: json['targetId'] as int,
      targetSnippet: json['targetSnippet'] as String?,
      targetAuthorId: json['targetAuthorId'] as int?,
      targetAuthorDisplayName: json['targetAuthorDisplayName'] as String?,
      reason: json['reason'] as String,
      detail: json['detail'] as String?,
      state: json['state'] as String? ?? 'PENDING',
      createdAt: json['createdAt'] as String? ?? '',
    );
  }
}

