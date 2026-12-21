import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../domain/models/chat_models.dart';
import '../controllers/chat_media_controller.dart';

class ChatMediaQueue extends StatelessWidget {
  final ChatMediaController controller;
  const ChatMediaQueue({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) =>
          Column(mainAxisSize: MainAxisSize.min, children: [
            if (controller.error != null)
              Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(controller.error!,
                      style: TextStyle(
                          color: CommunityTheme.of(context).destructiveColor))),
            if (controller.galleryDrafts.isNotEmpty)
              Container(
                  color: CommunityTheme.of(context).surfaceColor,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            'Đã chọn ${controller.galleryDrafts.length} tệp · Mỗi tệp một tin nhắn',
                            style: TextStyle(
                                fontSize: 11,
                                color: CommunityTheme.of(context)
                                    .textSecondaryColor)),
                        SizedBox(
                            height: 142,
                            child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  for (final draft in controller.galleryDrafts)
                                    Container(
                                        width: 140,
                                        margin: const EdgeInsets.only(
                                            right: 8, top: 6),
                                        child: Column(children: [
                                          Stack(children: [
                                            ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                child: SizedBox(
                                                    width: 140,
                                                    height: 70,
                                                    child: draft.type ==
                                                            ChatMessageType
                                                                .image
                                                        ? Image.file(draft.file,
                                                            fit: BoxFit.cover,
                                                            cacheWidth: 280,
                                                            errorBuilder: (_, __,
                                                                    ___) =>
                                                                const Icon(Icons
                                                                    .broken_image_outlined))
                                                        : ColoredBox(
                                                            color: CommunityTheme.of(context)
                                                                .receivedMessageColor,
                                                            child: const Icon(
                                                                Icons.videocam_outlined)))),
                                            if (draft.phase !=
                                                ChatMediaPhase.sending)
                                              Positioned(
                                                  right: 0,
                                                  top: 0,
                                                  child: IconButton.filledTonal(
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      tooltip: draft.busy
                                                          ? 'Hủy tải lên'
                                                          : 'Bỏ tệp',
                                                      onPressed: () =>
                                                          controller
                                                              .cancel(draft),
                                                      icon: const Icon(
                                                          Icons.close,
                                                          size: 16))),
                                          ]),
                                          if (draft.phase ==
                                              ChatMediaPhase.uploading)
                                            Column(children: [
                                              LinearProgressIndicator(
                                                  value: draft.progress),
                                              Text(
                                                  draft.progress < 1
                                                      ? 'Đang tải lên ${(draft.progress * 100).floor()}%'
                                                      : 'Máy chủ đang kiểm tra tệp...',
                                                  style: const TextStyle(
                                                      fontSize: 10))
                                            ]),
                                          if (draft.phase ==
                                              ChatMediaPhase.sending)
                                            const Text('Đang gửi...',
                                                style: TextStyle(fontSize: 11)),
                                          if (draft.phase ==
                                              ChatMediaPhase.failed)
                                            Tooltip(
                                                message: draft.error ??
                                                    'Không thể gửi tệp',
                                                child: TextButton(
                                                    onPressed: controller
                                                            .sending
                                                        ? null
                                                        : () => controller
                                                            .retry(draft),
                                                    child: const Text(
                                                        'Gửi thất bại · Thử lại',
                                                        style: TextStyle(
                                                            fontSize: 11)))),
                                        ])),
                                ])),
                      ])),
          ]));
}
