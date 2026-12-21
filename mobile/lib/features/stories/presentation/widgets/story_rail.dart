import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../domain/story_models.dart';
import '../controllers/stories_controller.dart';

class StoryRail extends StatelessWidget {
  final StoriesController controller;
  final String ownName;
  final String? ownAvatar;
  const StoryRail(
      {super.key, required this.controller, this.ownName = '', this.ownAvatar});
  Future<void> _open(BuildContext context, StoryGroup group) async {
    if (group.stories.isEmpty) return;
    await Navigator.of(context).pushNamed('/story-viewer',
        arguments: StoryViewerArgs(group.stories.map((s) => s.id)));
    if (context.mounted) await controller.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.userId == null) return const SizedBox.shrink();
        final colors = CommunityTheme.of(context), own = controller.own;
        Widget avatar(StoryGroup group) => InkWell(
            onTap: () => _open(context, group),
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
                width: 72,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: group.unseen
                              ? const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                      CommunityTheme.brandBlue,
                                      CommunityTheme.coverHighlight,
                                    ])
                              : null,
                          border: group.unseen
                              ? null
                              : Border.all(
                                  color: colors.borderColor, width: 1.5)),
                      child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                              color: colors.backgroundColor,
                              shape: BoxShape.circle),
                          child: ProfileAvatar(
                              displayName: group.author.displayName,
                              avatarId: group.author.avatarUrl,
                              radius: 24))),
                  const SizedBox(height: 4),
                  Text(
                      group.author.userId == controller.userId
                          ? 'Tin của bạn'
                          : group.author.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              group.unseen ? FontWeight.w600 : FontWeight.w400,
                          color: colors.textPrimaryColor)),
                ])));
        return Container(
            height: 78 + MediaQuery.textScalerOf(context).scale(12) * 1.5,
            decoration: BoxDecoration(
                color: colors.surfaceColor,
                border: Border(
                    bottom:
                        BorderSide(color: colors.borderSoftColor, width: 0.8))),
            child: ListView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                children: [
                  SizedBox(
                      width: 72,
                      child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () async {
                            await Navigator.of(context)
                                .pushNamed('/create-story');
                            if (context.mounted) await controller.load();
                          },
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Semantics(
                                button: true,
                                label: 'Tạo tin',
                                child: Stack(children: [
                                  Padding(
                                      padding: const EdgeInsets.all(4.5),
                                      child: ProfileAvatar(
                                          displayName:
                                              own?.author.displayName ??
                                                  ownName,
                                          avatarId: own?.author.avatarUrl ??
                                              ownAvatar,
                                          radius: 24)),
                                  Positioned(
                                      right: 2,
                                      bottom: 2,
                                      child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                              color: CommunityTheme.brandBlue,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                  color: colors.backgroundColor,
                                                  width: 2)),
                                          child: const Icon(Icons.add_rounded,
                                              size: 15,
                                              color: CommunityTheme.onBrand))),
                                ])),
                            const SizedBox(height: 4),
                            Text('Tạo tin',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: colors.textPrimaryColor)),
                          ]))),
                  if (own != null && own.stories.isNotEmpty) avatar(own),
                  ...controller.items.map(avatar),
                  if (controller.loading || controller.loadingMore)
                    const SizedBox(
                        width: 60,
                        child: Center(
                            child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2)))),
                  if (controller.error != null)
                    TextButton(
                        onPressed: controller.load,
                        child: const Text('Thử lại')),
                  if (!controller.loading && controller.nextCursor != null)
                    IconButton(
                        tooltip: 'Xem thêm tin',
                        onPressed: () => controller.load(more: true),
                        icon: const Icon(Icons.chevron_right)),
                ]));
      });
}
