enum ReportTargetType {
  post,
  comment,
}

extension ReportTargetTypeExtension on ReportTargetType {
  String get value {
    switch (this) {
      case ReportTargetType.post:
        return 'POST';
      case ReportTargetType.comment:
        return 'COMMENT';
    }
  }

  static ReportTargetType fromString(String val) {
    if (val.toUpperCase() == 'COMMENT') {
      return ReportTargetType.comment;
    }
    return ReportTargetType.post;
  }
}

