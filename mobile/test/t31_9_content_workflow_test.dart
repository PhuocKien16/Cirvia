import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/appeals/domain/content_workflow.dart';
import 'package:cirvia_mobile/features/appeals/presentation/controllers/content_workflow_controller.dart';

class Repo implements ContentWorkflowRepository {
  Completer<WorkflowPage<ContentNotice>>? pending;
  final keys = <String>[];
  bool fail = false;
  Map<String, dynamic> get d => {
        'id': 1,
        'postId': 2,
        'targetId': 2,
        'targetType': 'POST',
        'action': 'HIDE',
        'reason': 'Admin reason',
        'currentEffectiveVisibility': 'HIDDEN',
        'ownText': 'Own text',
        'imageUrls': <String>[],
        'eligibleForAppeal': true,
        'appealId': null,
        'appealStatus': null
      };
  @override
  Future<WorkflowPage<ContentNotice>> notices(int page) async => pending == null
      ? WorkflowPage<ContentNotice>([], page, 0)
      : await pending!.future;
  @override
  Future<int> unread() async => 3;
  @override
  Future<void> markRead(int id) async {}
  @override
  Future<WorkflowPage<OwnerDecision>> decisions(int page) async =>
      WorkflowPage([OwnerDecision.fromJson(d)], page, 1);
  @override
  Future<OwnerDecision> decision(int id) async => OwnerDecision.fromJson(d);
  @override
  Future<OwnerAppeal> appeal(int id) async => OwnerAppeal.fromJson({
        'id': id,
        'reason': 'Owner reason',
        'status': 'SUBMITTED',
        'reviewReason': null,
        'decision': {
          ...d,
          'appealId': id,
          'appealStatus': 'SUBMITTED',
          'eligibleForAppeal': false
        }
      });
  @override
  Future<OwnerAppeal> submit(int id, String reason, String key) async {
    keys.add(key);
    if (fail) throw Exception('timeout');
    return appeal(5);
  }

  @override
  Future<Uint8List> image(String url) async => Uint8List(0);
}

void main() {
  test(
      'session switch clears content inbox and ignores late previous-user result',
      () async {
    final r = Repo()..pending = Completer();
    final c = ContentInboxController(r);
    c.bindSession(1);
    final load = c.refresh();
    c.bindSession(2);
    r.pending!.complete(WorkflowPage([
      ContentNotice.fromJson({
        'id': 8,
        'decisionId': 1,
        'message': 'private owner notice',
        'createdAt': '2026-11-21T00:00:00Z',
        'readAt': null
      })
    ], 0, 1));
    await load;
    expect(c.items, isEmpty);
    expect(c.unreadCount, isNull);
    c.dispose();
  });
  test('count comes from repository and clears on logout', () async {
    final c = ContentInboxController(Repo());
    c.bindSession(1);
    await c.loadCount();
    expect(c.unreadCount, 3);
    c.clear();
    expect(c.unreadCount, isNull);
    c.dispose();
  });
  test('uncertain submit keeps UUID for retry and changes it for new intent',
      () async {
    final r = Repo()..fail = true, c = OwnerDecisionController(r);
    await c.load(id: 1);
    expect(await c.submit('My context'), false);
    await c.submit('My context');
    expect(r.keys[0], r.keys[1]);
    await c.submit('Changed context');
    expect(r.keys[2], isNot(r.keys[0]));
    c.dispose();
  });
  test(
      'successful appeal removes compose action and shows actual server outcome',
      () async {
    final r = Repo(), c = OwnerDecisionController(r);
    await c.load(id: 1);
    expect(await c.submit('Please review'), true);
    expect(c.selected!.canAppeal, false);
    expect(c.appeal!.id, 5);
    expect(await c.submit('Duplicate'), false);
    expect(r.keys, hasLength(1));
    c.dispose();
  });
}
