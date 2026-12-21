import 'package:flutter/material.dart';
import '../controllers/blocking_controller.dart';

Future<bool> confirmBlockChange(BuildContext context,
    BlockingController controller, int userId, String displayName,
    {required bool block}) async {
  final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
              title: Text(block ? 'Chặn người dùng' : 'Bỏ chặn'),
              content: Text(block
                  ? 'Bạn có chắc chắn muốn chặn $displayName? Các lời mời và quan hệ bạn bè giữa hai tài khoản sẽ kết thúc.'
                  : 'Bạn có chắc chắn muốn bỏ chặn $displayName? Quan hệ bạn bè trước đây sẽ không tự khôi phục.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('Hủy')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: Text(block ? 'Chặn' : 'Bỏ chặn'))
              ]));
  if (confirmed != true || !context.mounted) return false;
  final success = await controller.setBlocked(userId, block);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(success
            ? (block
                ? 'Đã chặn tài khoản.'
                : 'Đã bỏ chặn. Bạn bè không được tự khôi phục.')
            : (controller.errorFor(userId) ??
                'Không thể cập nhật chặn tài khoản. Vui lòng thử lại.'))));
  }
  return success;
}

class BlockUserAction extends StatelessWidget {
  final BlockingController controller;
  final int userId;
  final String displayName;
  final VoidCallback? onChanged;
  const BlockUserAction(
      {super.key,
      required this.controller,
      required this.userId,
      required this.displayName,
      this.onChanged});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final relationship = controller.relationships.relationshipFor(userId);
        final ownBlock = relationship?.blockedByMe == true;
        return PopupMenuButton<String>(
            tooltip: 'Tùy chọn tài khoản',
            enabled: relationship != null && !controller.isBusy(userId),
            onSelected: (_) async {
              final changed = await confirmBlockChange(
                  context, controller, userId, displayName,
                  block: !ownBlock);
              if (changed) onChanged?.call();
            },
            itemBuilder: (_) => [
                  PopupMenuItem(
                      value: 'block',
                      child: Text(ownBlock ? 'Bỏ chặn' : 'Chặn người dùng'))
                ]);
      });
}
