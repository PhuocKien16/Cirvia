import 'dart:math';
import 'dart:typed_data';

class WorkflowPage<T> {
  final List<T> items;
  final int page, totalPages;
  WorkflowPage(this.items, this.page, this.totalPages);
}

class ContentNotice {
  final int id, decisionId;
  final int? appealId;
  final String message;
  final DateTime createdAt;
  final bool unread;
  ContentNotice.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        decisionId = j['decisionId'] as int,
        appealId = j['appealId'] as int?,
        message = j['message'] as String,
        createdAt = DateTime.parse(j['createdAt'] as String),
        unread = j['readAt'] == null;
}

class OwnerDecision {
  final int id, postId, targetId;
  final int? appealId;
  final String targetType, action, reason, visibility;
  final String? text, appealStatus;
  final List<String> images;
  final bool canAppeal;
  OwnerDecision.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        postId = j['postId'] as int,
        targetId = j['targetId'] as int,
        appealId = j['appealId'] as int?,
        targetType = j['targetType'] as String,
        action = j['action'] as String,
        reason = j['reason'] as String,
        visibility = j['currentEffectiveVisibility'] as String,
        text = j['ownText'] as String?,
        appealStatus = j['appealStatus'] as String?,
        images = List<String>.from(j['imageUrls'] as List),
        canAppeal = j['eligibleForAppeal'] as bool;
}

class OwnerAppeal {
  final int id;
  final String reason, status;
  final String? reviewReason;
  final OwnerDecision decision;
  OwnerAppeal.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        reason = j['reason'] as String,
        status = j['status'] as String,
        reviewReason = j['reviewReason'] as String?,
        decision =
            OwnerDecision.fromJson(j['decision'] as Map<String, dynamic>);
}

abstract interface class ContentWorkflowRepository {
  Future<Uint8List> image(String url);
  Future<WorkflowPage<ContentNotice>> notices(int page);
  Future<int> unread();
  Future<void> markRead(int id);
  Future<WorkflowPage<OwnerDecision>> decisions(int page);
  Future<OwnerDecision> decision(int id);
  Future<OwnerAppeal> appeal(int id);
  Future<OwnerAppeal> submit(int decisionId, String reason, String key);
}

String workflowRequestId() {
  final r = Random.secure(), b = List.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final h = b.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

String appealStatusLabel(String value) => switch (value) {
      'SUBMITTED' => 'Đang chờ xem xét',
      'ACCEPTED' => 'Đã chấp nhận',
      'REJECTED' => 'Đã từ chối',
      _ => value
    };
