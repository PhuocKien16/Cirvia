import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../../appeals/domain/content_workflow.dart'
    show workflowRequestId, WorkflowPage;
import '../domain/push_models.dart';

class LocalPushPreferences implements PushPreferences {
  @override
  Future<bool?> enabled() async =>
      (await SharedPreferences.getInstance()).getBool('cirvia.push.enabled');
  @override
  Future<void> setEnabled(bool value) async {
    final ok = await (await SharedPreferences.getInstance())
        .setBool('cirvia.push.enabled', value);
    if (!ok) throw StateError('Preference could not be saved');
  }

  @override
  Future<String> installation() async {
    final prefs = await SharedPreferences.getInstance();
    final old = prefs.getString('cirvia.push.installation');
    if (old != null) return old;
    final id = workflowRequestId();
    if (!await prefs.setString('cirvia.push.installation', id)) {
      throw StateError('Installation could not be saved');
    }
    return id;
  }
}

class PushApiRepository implements PushRepository, PushActivityRepository {
  final ApiClient api;
  PushApiRepository(this.api);
  @override
  Future<WorkflowPage<ActivityNotice>> activities(int p) async {
    final j = await api.get('/notifications/activity?page=$p&size=20');
    return WorkflowPage(
        (j['content'] as List)
            .map((n) => ActivityNotice.fromJson(n as Map<String, dynamic>))
            .toList(),
        j['number'] as int,
        j['totalPages'] as int);
  }

  @override
  Future<int> unreadActivity() async {
    final j = await api.get('/notifications/activity/unread-count');
    final count = j['unreadCount'];
    if (count is! int || count < 0) {
      throw ApiException('Số thông báo không hợp lệ.');
    }
    return count;
  }

  @override
  Future<void> readActivity(int id) async {
    await api.post('/notifications/activity/$id/read');
  }

  @override
  Future<void> register(String installation, String token) async {
    await api.put('/push/devices/$installation', body: {'token': token});
  }

  @override
  Future<bool> deliveryConfigured() async {
    final status = await api.get('/push/status');
    return status['schemaReady'] == true &&
        status['deliveryConfigured'] == true;
  }

  @override
  Future<void> revoke(String installation) async {
    await api.delete('/push/devices/$installation');
  }

  @override
  Future<PushRoute> resolve(int id) async {
    final j = await api.get('/push/events/$id');
    if (j is! Map<String, dynamic> ||
        !const {'CHAT', 'NOTIFICATIONS', 'DECISION', 'POST'}
            .contains(j['kind']) ||
        j['referenceId'] is! int ||
        (j['referenceId'] as int) < 1) {
      throw ApiException('Thông báo không còn khả dụng.');
    }
    return PushRoute(j['kind'] as String, j['referenceId'] as int,
        postId: j['postId'] as int?, commentId: j['commentId'] as int?);
  }
}
