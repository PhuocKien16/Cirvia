enum ReportReason {
  inappropriate,
  spam,
  harassment,
  falseInformation,
  dangerous,
  other,
}

extension ReportReasonExtension on ReportReason {
  String get displayName {
    switch (this) {
      case ReportReason.inappropriate:
        return 'Nội dung không phù hợp';
      case ReportReason.spam:
        return 'Spam hoặc quảng cáo';
      case ReportReason.harassment:
        return 'Quấy rối hoặc xúc phạm';
      case ReportReason.falseInformation:
        return 'Thông tin sai lệch';
      case ReportReason.dangerous:
        return 'Nội dung nguy hiểm';
      case ReportReason.other:
        return 'Lý do khác';
    }
  }

  String get value {
    switch (this) {
      case ReportReason.inappropriate:
        return 'INAPPROPRIATE';
      case ReportReason.spam:
        return 'SPAM';
      case ReportReason.harassment:
        return 'HARASSMENT';
      case ReportReason.falseInformation:
        return 'FALSE_INFORMATION';
      case ReportReason.dangerous:
        return 'DANGEROUS';
      case ReportReason.other:
        return 'OTHER';
    }
  }

  static ReportReason fromString(String val) {
    switch (val.toUpperCase()) {
      case 'INAPPROPRIATE':
        return ReportReason.inappropriate;
      case 'SPAM':
        return ReportReason.spam;
      case 'HARASSMENT':
        return ReportReason.harassment;
      case 'FALSE_INFORMATION':
        return ReportReason.falseInformation;
      case 'DANGEROUS':
        return ReportReason.dangerous;
      case 'OTHER':
      default:
        return ReportReason.other;
    }
  }
}

