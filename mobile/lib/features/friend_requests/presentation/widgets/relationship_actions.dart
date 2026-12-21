import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';
import 'friend_response_buttons.dart';
import '../../domain/models/friend_request_model.dart';
import '../controllers/friend_request_controller.dart';

class RelationshipActions extends StatefulWidget {
  final int userId;
  final FriendRequestController controller;
  final Widget? friendsOptions;

  /// Profile uses paired incoming actions; other entry points keep their layout.
  final bool profileStyle;
  final bool compact;
  const RelationshipActions(
      {super.key,
      required this.userId,
      required this.controller,
      this.profileStyle = false,
      this.compact = false,
      this.friendsOptions});
  @override
  State<RelationshipActions> createState() => _RelationshipActionsState();
}

class _RelationshipActionsState extends State<RelationshipActions> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.loadRelationship(widget.userId);
    });
  }

  @override
  void didUpdateWidget(covariant RelationshipActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.controller != widget.controller) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.controller.loadRelationship(widget.userId);
      });
    }
  }

  Future<void> _send() async {
    final success = await widget.controller.send(widget.userId);
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã gửi lời mời kết bạn.')));
    }
  }

  Future<void> _respond(
      RelationshipModel relationship, FriendRequestAction action) async {
    final success = await widget.controller.respond(
        userId: widget.userId,
        requestId: relationship.requestId!,
        version: relationship.version!,
        action: action);
    if (success && mounted) {
      final message = switch (action) {
        FriendRequestAction.accept => 'Đã chấp nhận lời mời.',
        FriendRequestAction.reject => 'Đã từ chối lời mời.',
        FriendRequestAction.cancel => 'Đã hủy lời mời.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _showResponse(RelationshipModel relationship) async {
    final action = await showModalBottomSheet<FriendRequestAction>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final content = Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    relationship.state == RelationshipState.requestSent
                        ? 'Lời mời đã gửi'
                        : 'Phản hồi lời mời',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 20),
                if (relationship.state == RelationshipState.requestReceived &&
                    widget.compact)
                  FriendResponseButtons(
                      onAccept: () => Navigator.pop(
                          sheetContext, FriendRequestAction.accept),
                      onReject: () => Navigator.pop(
                          sheetContext, FriendRequestAction.reject))
                else if (relationship.state ==
                    RelationshipState.requestReceived) ...[
                  FilledButton(
                      onPressed: () => Navigator.pop(
                          sheetContext, FriendRequestAction.accept),
                      child: const Text('Chấp nhận')),
                  const SizedBox(height: 8),
                  OutlinedButton(
                      onPressed: () => Navigator.pop(
                          sheetContext, FriendRequestAction.reject),
                      child: const Text('Từ chối')),
                ] else
                  OutlinedButton(
                      onPressed: () => Navigator.pop(
                          sheetContext, FriendRequestAction.cancel),
                      child: const Text('Hủy lời mời')),
              ]),
        );
        return widget.compact
            ? CommunityPage(builder: (_) => content)
            : content;
      },
    );
    if (mounted && action != null) await _respond(relationship, action);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final relationship = widget.controller.relationshipFor(widget.userId);
          final busy = widget.controller.isBusy(widget.userId);
          final error = widget.controller.errorFor(widget.userId);
          if (widget.compact) return _compactAction(relationship, busy, error);
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final height = 48.0 * (scale < 1 ? 1 : scale);
          final shape =
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
          final primaryStyle = FilledButton.styleFrom(
              minimumSize: Size(0, height),
              shape: shape,
              backgroundColor: CommunityTheme.brandBlue,
              foregroundColor: CommunityTheme.onBrand);
          final secondaryStyle = OutlinedButton.styleFrom(
              minimumSize: Size(0, height),
              shape: shape,
              foregroundColor: Theme.of(context).colorScheme.primary);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (relationship == null)
                  busy
                      ? const Center(
                          child: Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator()))
                      : OutlinedButton.icon(
                          onPressed: () =>
                              widget.controller.loadRelationship(widget.userId),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tải trạng thái kết bạn'))
                else ...[
                  if (busy) const LinearProgressIndicator(),
                  const SizedBox(height: 4),
                  switch (relationship.state) {
                    RelationshipState.unavailable => const Text(
                        'Không thể tương tác với tài khoản này.',
                        textAlign: TextAlign.center),
                    RelationshipState.notFriends => FilledButton.icon(
                        style: widget.profileStyle ? primaryStyle : null,
                        onPressed: busy ? null : _send,
                        icon: const Icon(Icons.person_add_alt_1),
                        label: const Text('Kết bạn')),
                    RelationshipState.requestSent => OutlinedButton.icon(
                        style: widget.profileStyle ? secondaryStyle : null,
                        onPressed:
                            busy ? null : () => _showResponse(relationship),
                        icon: const Icon(Icons.schedule),
                        label: const Text('Đã gửi lời mời')),
                    RelationshipState.requestReceived => widget.profileStyle
                        ? SizedBox(
                            height: height,
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                      child: FilledButton(
                                          key: const ValueKey(
                                              'profile-accept-request'),
                                          style: primaryStyle,
                                          onPressed: busy
                                              ? null
                                              : () => _respond(relationship,
                                                  FriendRequestAction.accept),
                                          child: const Text('Chấp nhận'))),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: OutlinedButton(
                                          key: const ValueKey(
                                              'profile-reject-request'),
                                          style: secondaryStyle,
                                          onPressed: busy
                                              ? null
                                              : () => _respond(relationship,
                                                  FriendRequestAction.reject),
                                          child: const Text('Từ chối'))),
                                ]))
                        : FilledButton.icon(
                            onPressed:
                                busy ? null : () => _showResponse(relationship),
                            icon: const Icon(Icons.people_outline),
                            label: const Text('Phản hồi lời mời')),
                    RelationshipState.friends => Row(children: [
                        Expanded(
                            child: OutlinedButton.icon(
                                style:
                                    widget.profileStyle ? secondaryStyle : null,
                                onPressed: null,
                                icon: const Icon(Icons.how_to_reg),
                                label: const Text('Bạn bè'))),
                        if (widget.friendsOptions != null)
                          widget.friendsOptions!,
                      ]),
                  },
                ],
                if (error != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(error,
                          style:
                              TextStyle(color: AppTheme.of(context).errorColor),
                          textAlign: TextAlign.center)),
              ]);
        },
      );

  Widget _compactAction(
      RelationshipModel? relationship, bool busy, String? error) {
    final state = relationship?.state;
    final label = switch (state) {
      RelationshipState.notFriends => 'Kết bạn',
      RelationshipState.requestSent => 'Đã gửi lời mời',
      RelationshipState.requestReceived => 'Phản hồi lời mời',
      RelationshipState.friends => 'Bạn bè',
      RelationshipState.unavailable => 'Không khả dụng',
      null => busy ? 'Đang tải' : 'Thử lại',
    };
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final friends = state == RelationshipState.friends;
    final primary = state == RelationshipState.notFriends;
    final style = FilledButton.styleFrom(
      backgroundColor: primary
          ? CommunityTheme.brandBlue
          : friends
              ? CommunityTheme.of(context).primaryTint
              : CommunityTheme.of(context).surfaceColor,
      foregroundColor: primary
          ? CommunityTheme.onBrand
          : friends
              ? CommunityTheme.of(context).primaryColor
              : CommunityTheme.of(context).textSecondaryColor,
      disabledBackgroundColor: CommunityTheme.of(context).primaryTint,
      disabledForegroundColor: friends
          ? CommunityTheme.of(context).primaryColor
          : CommunityTheme.of(context).textSecondaryColor,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
              color: primary || friends
                  ? Colors.transparent
                  : CommunityTheme.of(context).borderColor)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      minimumSize: const Size(0, 44),
      textStyle: const TextStyle(
          fontSize: 12, height: 1.2, fontWeight: FontWeight.w600),
    );
    VoidCallback? onTap;
    if (!busy) {
      onTap = switch (state) {
        RelationshipState.notFriends => _send,
        RelationshipState.requestSent ||
        RelationshipState.requestReceived =>
          () => _showResponse(relationship!),
        null => () => widget.controller.loadRelationship(widget.userId),
        _ => null,
      };
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Semantics(
          selected: friends,
          child: SizedBox(
              width: double.infinity,
              height: 44 * (scale < 1 ? 1 : scale),
              child: FilledButton(
                  key: ValueKey('relationship-action-${widget.userId}'),
                  style: style,
                  onPressed: onTap,
                  child: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(label, textAlign: TextAlign.center)))),
      if (error != null)
        Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(error,
                style: TextStyle(
                    fontSize: 11, color: CommunityTheme.of(context).errorColor),
                textAlign: TextAlign.center)),
    ]);
  }
}
