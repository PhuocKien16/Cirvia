import 'package:flutter/material.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../settings/presentation/widgets/settings_page.dart';
import '../controllers/blocking_controller.dart';
import '../widgets/block_user_action.dart';

class BlockedUsersScreen extends StatefulWidget {
  final BlockingController controller;
  const BlockedUsersScreen({super.key, required this.controller});
  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.controller.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SettingsPage(
      builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Tài khoản đã chặn')),
          body: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final c = widget.controller;
                return SafeArea(
                    top: false,
                    child: RefreshIndicator(
                        onRefresh: c.refresh,
                        child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            children: [
                              if (c.loading) const LinearProgressIndicator(),
                              if (c.error != null) ...[
                                Text(c.error!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: CommunityTheme.of(context)
                                            .destructiveColor,
                                        height: 1.5)),
                                TextButton(
                                    onPressed: c.refresh,
                                    child: const Text('Thử lại'))
                              ],
                              if (!c.loading &&
                                  c.error == null &&
                                  c.items.isEmpty)
                                Card(
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 24, vertical: 36),
                                        child: Column(children: [
                                          Icon(Icons.person_off_outlined,
                                              size: 40,
                                              color: CommunityTheme.of(context)
                                                  .primaryColor),
                                          const SizedBox(height: 16),
                                          const Text(
                                              'Bạn chưa chặn tài khoản nào.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  height: 1.5)),
                                        ]))),
                              for (final user in c.items)
                                Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Card(
                                        child: Padding(
                                            padding: const EdgeInsets.all(16),
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  Row(children: [
                                                    ProfileAvatar(
                                                        displayName:
                                                            user.displayName,
                                                        avatarId: user.avatarId,
                                                        radius: 24,
                                                        backgroundColor:
                                                            CommunityTheme.of(
                                                                    context)
                                                                .primarySoft,
                                                        foregroundColor:
                                                            CommunityTheme.of(
                                                                    context)
                                                                .primaryColor),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                        child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                          Text(user.displayName,
                                                              maxLines: 2,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                  color: CommunityTheme.of(
                                                                          context)
                                                                      .textPrimaryColor,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600)),
                                                          const SizedBox(
                                                              height: 4),
                                                          Text(
                                                              'Đã chặn ${DateFormatter.timeAgo(user.blockedAt)}',
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  height: 1.4,
                                                                  color: CommunityTheme.of(
                                                                          context)
                                                                      .textSecondaryColor)),
                                                        ]))
                                                  ]),
                                                  const SizedBox(height: 12),
                                                  if (c.isBusy(user.userId))
                                                    const LinearProgressIndicator(),
                                                  OutlinedButton(
                                                      onPressed: c.isBusy(
                                                              user.userId)
                                                          ? null
                                                          : () =>
                                                              confirmBlockChange(
                                                                  context,
                                                                  c,
                                                                  user.userId,
                                                                  user
                                                                      .displayName,
                                                                  block: false),
                                                      child: const Text(
                                                          'Bỏ chặn')),
                                                  if (c.errorFor(user.userId) !=
                                                      null)
                                                    Text(
                                                        c.errorFor(
                                                            user.userId)!,
                                                        style: const TextStyle(
                                                            color: SettingsPage
                                                                .destructive,
                                                            height: 1.5)),
                                                ])))),
                              if (c.loadingMore)
                                const Center(child: CircularProgressIndicator())
                              else if (c.moreError != null)
                                TextButton(
                                    onPressed: c.loadMore,
                                    child: Text('${c.moreError}\nThử lại'))
                              else if (c.hasMore)
                                TextButton(
                                    onPressed: c.loading ? null : c.loadMore,
                                    child: const Text('Xem thêm')),
                            ])));
              })));
}
