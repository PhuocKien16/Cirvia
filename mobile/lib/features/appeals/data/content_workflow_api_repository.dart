import '../../../core/network/api_client.dart';
import 'dart:typed_data';
import '../domain/content_workflow.dart';

class ContentWorkflowApiRepository implements ContentWorkflowRepository {
  final ApiClient api;
  ContentWorkflowApiRepository(this.api);
  @override
  Future<Uint8List> image(String url) => api.privateUploadBytes(url);
  WorkflowPage<T> page<T>(dynamic j, T Function(Map<String, dynamic>) parse) {
    try {
      return WorkflowPage(
          (j['content'] as List)
              .map((e) => parse(e as Map<String, dynamic>))
              .toList(),
          j['number'] as int,
          j['totalPages'] as int);
    } catch (_) {
      throw ApiException('Dữ liệu kiểm duyệt không hợp lệ.');
    }
  }

  @override
  Future<WorkflowPage<ContentNotice>> notices(int p) async => page(
      await api.get('/notifications/content?page=$p&size=20'),
      ContentNotice.fromJson);
  @override
  Future<int> unread() async {
    final j = await api.get('/notifications/content/unread-count');
    final count = j['unreadCount'];
    if (count is! int || count < 0) {
      throw ApiException('Số thông báo không hợp lệ.');
    }
    return count;
  }

  @override
  Future<void> markRead(int id) async {
    await api.post('/notifications/content/$id/read');
  }

  @override
  Future<WorkflowPage<OwnerDecision>> decisions(int p) async => page(
      await api.get('/me/enforcement-decisions?page=$p&size=20'),
      OwnerDecision.fromJson);
  @override
  Future<OwnerDecision> decision(int id) async => OwnerDecision.fromJson(
      await api.get('/me/enforcement-decisions/$id') as Map<String, dynamic>);
  @override
  Future<OwnerAppeal> appeal(int id) async => OwnerAppeal.fromJson(
      await api.get('/me/appeals/$id') as Map<String, dynamic>);
  @override
  Future<OwnerAppeal> submit(int id, String reason, String key) async =>
      OwnerAppeal.fromJson(await api.post('/enforcement-decisions/$id/appeals',
          body: {'commandKey': key, 'reason': reason}) as Map<String, dynamic>);
}
