import 'package:flutter/material.dart';
import '../../../friend_requests/domain/models/friend_request_model.dart';
import '../controllers/friends_controller.dart';

class UnfriendMenu extends StatelessWidget {
  final int userId;
  final int? version;
  final FriendsController controller;
  final bool profileButton;
  final String? displayName;
  const UnfriendMenu(
      {super.key,
      required this.userId,
      this.version,
      this.profileButton = false,
      this.displayName,
      required this.controller});

  Future<void> _confirm(BuildContext context, int version) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: const Text('Hủy kết bạn?'),
              content: Text(
                  'Bạn có chắc muốn hủy kết bạn với ${displayName ?? 'người dùng này'}?'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Hủy')),
                FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor:
                            Theme.of(dialogContext).colorScheme.error,
                        foregroundColor:
                            Theme.of(dialogContext).colorScheme.onError),
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Hủy kết bạn')),
              ],
            ));
    if (confirmed != true || !context.mounted) return;
    final success = await controller.unfriend(userId, version);
    if (success && messenger.mounted) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(const SnackBar(content: Text('Đã hủy kết bạn.')));
    } else if (!success && messenger.mounted) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
          content: Text(controller.actionError ??
              'Không thể hủy kết bạn. Vui lòng thử lại.'),
          action: SnackBarAction(
              label: 'Thử lại',
              onPressed: () {
                final relationship =
                    controller.relationships.relationshipFor(userId);
                if (context.mounted &&
                    relationship?.state == RelationshipState.friends &&
                    relationship?.version != null &&
                    !controller.isBusy(userId)) {
                  _confirm(context, relationship!.version!);
                }
              })));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final relationship = controller.relationships.relationshipFor(userId);
        final currentVersion = version ?? relationship?.version;
        if (version == null &&
            relationship?.state != RelationshipState.friends) {
          return const SizedBox.shrink();
        }
        return PopupMenuButton<String>(
          key: profileButton ? const ValueKey('profile-friends-menu') : null,
          tooltip: profileButton ? 'Bạn bè, mở tùy chọn' : 'Tùy chọn bạn bè',
          position: PopupMenuPosition.under,
          offset: const Offset(0, 4),
          enabled: currentVersion != null && !controller.isBusy(userId),
          icon: profileButton ? null : const Icon(Icons.more_horiz),
          onSelected: (_) => _confirm(context, currentVersion!),
          itemBuilder: (_) => [
            PopupMenuItem(
                value: 'unfriend',
                child: Text('Hủy kết bạn',
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)))
          ],
          child: profileButton
              ? _profileButton(context, controller.isBusy(userId))
              : null,
        );
      });

  Widget _profileButton(BuildContext context, bool busy) => Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border:
              Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (busy)
          const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2))
        else
          const Icon(Icons.check, size: 18),
        const SizedBox(width: 6),
        const Flexible(
            child: Text('Bạn bè',
                maxLines: 2,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600))),
        const SizedBox(width: 4),
        const Icon(Icons.keyboard_arrow_down, size: 18),
      ]));
}
