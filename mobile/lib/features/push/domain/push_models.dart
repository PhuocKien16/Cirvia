import '../../appeals/domain/content_workflow.dart' show WorkflowPage;

class ActivityNotice {
  final int id, postId;
  final int? commentId;
  final String message;
  final DateTime createdAt;
  final bool unread;
  ActivityNotice.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        postId = j['postId'] as int,
        commentId = j['commentId'] as int?,
        message = j['message'] as String,
        createdAt = DateTime.parse(j['createdAt'] as String),
        unread = j['readAt'] == null;
}

abstract interface class PushActivityRepository {
  Future<WorkflowPage<ActivityNotice>> activities(int page);
  Future<int> unreadActivity();
  Future<void> readActivity(int id);
}

class PushEnvelope {
  final int eventId, recipientId;
  final String kind;
  const PushEnvelope(this.eventId, this.recipientId, this.kind);
  static PushEnvelope? parse(Map<String, dynamic> data) {
    if (data['v'] != '1' ||
        !const {
          'CHAT',
          'FRIEND',
          'CONTENT',
          'COMMENT',
          'POST_REACTION',
          'COMMENT_REACTION'
        }.contains(data['kind'])) {
      return null;
    }
    final event = int.tryParse('${data['eventId']}'),
        recipient = int.tryParse('${data['recipientId']}');
    if (event == null || event < 1 || recipient == null || recipient < 1) {
      return null;
    }
    return PushEnvelope(event, recipient, data['kind'] as String);
  }

  @override
  String toString() => 'PushEnvelope[metadata only]';
}

enum PushPermission { granted, denied, unavailable }

abstract interface class PushPlatform {
  Stream<PushEnvelope> get foreground;
  Stream<PushEnvelope> get taps;
  Stream<String> get tokenChanges;
  Future<bool> initialize();
  Future<PushPermission> permission({bool request = false});
  Future<String?> token();
  Future<void> deleteToken();
}

abstract interface class PushPreferences {
  // null means this installation has never made a push choice.
  Future<bool?> enabled();
  Future<void> setEnabled(bool value);
  Future<String> installation();
}

class PushRoute {
  final String kind;
  final int referenceId;
  final int? postId, commentId;
  const PushRoute(this.kind, this.referenceId, {this.postId, this.commentId});
}

class PushNavigation {
  final String route;
  final Object? arguments;
  const PushNavigation(this.route, [this.arguments]);
}

abstract interface class PushRepository {
  Future<void> register(String installation, String token);
  Future<bool> deliveryConfigured();
  Future<void> revoke(String installation);
  Future<PushRoute> resolve(int eventId);
}
