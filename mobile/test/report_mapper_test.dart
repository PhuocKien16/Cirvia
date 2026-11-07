import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/reports/data/dto/report_dto.dart';
import 'package:cirvia_mobile/features/reports/data/mappers/report_mapper.dart';
import 'package:cirvia_mobile/features/reports/domain/models/report_reason.dart';
import 'package:cirvia_mobile/features/reports/domain/models/report_target_type.dart';

void main() {
  group('ReportMapper Tests', () {
    test('maps ReportDto correctly to ReportModel for POST', () {
      final dto = ReportDto(
        id: 12,
        reporterId: 3,
        reporterDisplayName: 'User C',
        targetType: 'POST',
        targetId: 44,
        targetSnippet: 'Bài viết có thông tin sai lệch...',
        targetAuthorId: 1,
        targetAuthorDisplayName: 'User A',
        reason: 'FALSE_INFORMATION',
        detail: 'Nội dung gây hiểu lầm nghiêm trọng.',
        state: 'PENDING',
        createdAt: '2026-11-07T12:00:00Z',
      );

      final model = ReportMapper.toDomain(dto);

      expect(model.id, 12);
      expect(model.reporterId, 3);
      expect(model.reporterDisplayName, 'User C');
      expect(model.targetType, ReportTargetType.post);
      expect(model.targetId, 44);
      expect(model.targetSnippet, 'Bài viết có thông tin sai lệch...');
      expect(model.targetAuthorId, 1);
      expect(model.targetAuthorDisplayName, 'User A');
      expect(model.reason, ReportReason.falseInformation);
      expect(model.detail, 'Nội dung gây hiểu lầm nghiêm trọng.');
      expect(model.state, 'PENDING');
      expect(model.createdAt.toUtc().year, 2026);
    });

    test('maps ReportDto correctly to ReportModel for COMMENT', () {
      final dto = ReportDto(
        id: 13,
        reporterId: 3,
        reporterDisplayName: 'User C',
        targetType: 'COMMENT',
        targetId: 88,
        targetSnippet: 'Bình luận xúc phạm...',
        targetAuthorId: 2,
        targetAuthorDisplayName: 'User B',
        reason: 'HARASSMENT',
        detail: null,
        state: 'PENDING',
        createdAt: '2026-11-07T12:05:00Z',
      );

      final model = ReportMapper.toDomain(dto);

      expect(model.id, 13);
      expect(model.targetType, ReportTargetType.comment);
      expect(model.targetId, 88);
      expect(model.reason, ReportReason.harassment);
      expect(model.detail, isNull);
      expect(model.state, 'PENDING');
    });
  });
}

