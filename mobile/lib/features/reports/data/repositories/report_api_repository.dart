import '../../../../core/network/api_client.dart';
import '../../domain/models/report_model.dart';
import '../../domain/models/report_reason.dart';
import '../../domain/models/report_target_type.dart';
import '../../domain/repositories/report_repository.dart';
import '../dto/report_dto.dart';
import '../mappers/report_mapper.dart';

class ReportApiRepository implements ReportRepository {
  final ApiClient _apiClient;

  ReportApiRepository(this._apiClient);

  @override
  Future<ReportModel> submitReport({
    required ReportTargetType targetType,
    required int targetId,
    required ReportReason reason,
    String? detail,
  }) async {
    try {
      final response = await _apiClient.post(
        '/reports',
        body: {
          'targetType': targetType.value,
          'targetId': targetId,
          'reason': reason.value,
          if (detail != null && detail.trim().isNotEmpty) 'detail': detail.trim(),
        },
      );

      final dto = ReportDto.fromJson(response as Map<String, dynamic>);
      return ReportMapper.toDomain(dto);
    } on ApiException catch (e) {
      if (e.statusCode == 409) {
        throw ApiException(
          'Bạn đã gửi báo cáo cho nội dung này trước đó và đang chờ xử lý.',
          code: 'DUPLICATE_REPORT',
          statusCode: 409,
        );
      }
      rethrow;
    }
  }
}

