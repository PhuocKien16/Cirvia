import 'package:flutter/material.dart';
import '../controllers/chat_inbox_controller.dart';

class StartChatButton extends StatelessWidget {
  final ChatInboxController controller;
  final int recipientId;
  final bool enabled;
  final bool profileStyle;
  const StartChatButton(
      {super.key,
      required this.controller,
      required this.recipientId,
      this.enabled = true,
      this.profileStyle = false});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => FilledButton(
          style: profileStyle
              ? FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)))
              : null,
          onPressed: controller.starting || !enabled
              ? null
              : () async {
                  final conversation = await controller.start(recipientId);
                  if (!context.mounted) return;
                  if (conversation != null) {
                    await Navigator.of(context).pushNamed('/chat-conversation',
                        arguments: conversation.id);
                  } else if (controller.startError != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(controller.startError!)));
                  }
                },
          child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                controller.starting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.chat_bubble, size: 18),
                const SizedBox(width: 6),
                const Flexible(
                    child: Text('Nhắn tin',
                        maxLines: 2, textAlign: TextAlign.center))
              ])));
}
