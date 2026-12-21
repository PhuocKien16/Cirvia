import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_list_state.dart';
import '../../domain/models/post_model.dart';
import '../controllers/saved_posts_controller.dart';

class SavedPostsPanel extends StatelessWidget {
  final SavedPostsController controller;
  final Widget Function(PostModel) itemBuilder;
  const SavedPostsPanel(
      {super.key, required this.controller, required this.itemBuilder});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Column(children: [
            if (controller.loading && controller.items.isEmpty)
              const _SavedPostsSkeleton()
            else if (controller.error == null && controller.items.isEmpty)
              Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                      color: CommunityTheme.of(context).surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: CommunityTheme.of(context).borderColor)),
                  child: Column(children: [
                    CircleAvatar(
                        radius: 30,
                        backgroundColor: CommunityTheme.of(context).primaryTint,
                        child: Icon(Icons.bookmark_border_rounded,
                            size: 30,
                            color: CommunityTheme.of(context).primaryColor)),
                    const SizedBox(height: 16),
                    Text('Bạn chưa lưu bài viết nào',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color:
                                CommunityTheme.of(context).textPrimaryColor)),
                    const SizedBox(height: 8),
                    Text('Nhấn Lưu trên bài viết để dễ dàng xem lại tại đây.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color:
                                CommunityTheme.of(context).textSecondaryColor)),
                  ])),
            if (controller.error != null)
              CommunityListState(
                  message: controller.error!,
                  icon: Icons.wifi_off_outlined,
                  onRetry: controller.refresh),
            ...controller.items.map(itemBuilder),
            if (controller.moreError != null)
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(controller.moreError!)),
            if (controller.loadingMore)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator())
            else if (controller.hasMore)
              TextButton(
                  onPressed: controller.loadMore,
                  child: Text(controller.moreError == null
                      ? 'Tải thêm bài đã lưu'
                      : 'Thử lại')),
          ]));
}

class _SavedPostsSkeleton extends StatelessWidget {
  const _SavedPostsSkeleton();
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Đang tải bài viết đã lưu',
      child: Column(
          children: List.generate(
              2,
              (_) => Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: CommunityTheme.of(context).surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: CommunityTheme.of(context).borderColor)),
                  child: Column(children: [
                    Row(children: [
                      CircleAvatar(
                          radius: 22,
                          backgroundColor:
                              CommunityTheme.of(context).primaryTint),
                      const SizedBox(width: 12),
                      Expanded(
                          child: LinearProgressIndicator(
                              value: 0,
                              minHeight: 14,
                              backgroundColor:
                                  CommunityTheme.of(context).primaryTint))
                    ]),
                    const SizedBox(height: 16),
                    for (final width in [1.0, .75])
                      Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                  widthFactor: width,
                                  child: Container(
                                      height: 12,
                                      color: CommunityTheme.of(context)
                                          .primaryTint)))),
                    const SizedBox(height: 20),
                    Container(
                        height: 36,
                        color: CommunityTheme.of(context).primaryTint),
                  ])))));
}
