import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/reports/domain/models/report_model.dart';
import 'package:cirvia_mobile/features/reports/domain/models/report_reason.dart';
import 'package:cirvia_mobile/features/reports/domain/models/report_target_type.dart';
import 'package:cirvia_mobile/features/reports/domain/repositories/report_repository.dart';
import 'package:cirvia_mobile/features/reports/presentation/controllers/report_controller.dart';

class FakeReportRepository implements ReportRepository {
  bool shouldFailDuplicate = false;

  @override
  Future<ReportModel> submitReport({
    required ReportTargetType targetType,
    required int targetId,
    required ReportReason reason,
    String? detail,
  }) async {
    if (shouldFailDuplicate) {
      throw Exception('Bạn đã gửi báo cáo cho nội dung này trước đó và đang chờ xử lý.');
    }
    return ReportModel(
      id: 99,
      reporterId: 1,
      reporterDisplayName: 'User B',
      targetType: targetType,
      targetId: targetId,
      reason: reason,
      detail: detail,
      state: 'PENDING',
      createdAt: DateTime.now(),
    );
  }
}

void main() {
  group('ReportController Tests', () {
    late FakeReportRepository fakeRepo;
    late ReportController controller;

    setUp(() {
      fakeRepo = FakeReportRepository();
      controller = ReportController(fakeRepo);
    });

    test('submitReport succeeds and resets loading state', () async {
      final report = await controller.submitReport(
        targetType: ReportTargetType.post,
        targetId: 42,
        reason: ReportReason.spam,
        detail: 'Spam link quảng cáo',
      );

      expect(report, isNotNull);
      expect(report!.targetId, 42);
      expect(report.reason, ReportReason.spam);
      expect(controller.isSubmitting, false);
      expect(controller.errorMessage, isNull);
    });

    test('submitReport handles error properly', () async {
      fakeRepo.shouldFailDuplicate = true;

      await expectLater(
        controller.submitReport(
          targetType: ReportTargetType.comment,
          targetId: 10,
          reason: ReportReason.harassment,
        ),
        throwsException,
      );

      expect(controller.isSubmitting, false);
    });
  });
}
