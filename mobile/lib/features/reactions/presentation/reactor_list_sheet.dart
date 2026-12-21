import 'package:flutter/material.dart';
import '../../../shared/theme/community_theme.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../domain/reaction.dart';
import '../domain/reactor.dart';
import 'reaction_controller.dart';
import 'reactor_list_controller.dart';

Future<void> showReactorList(BuildContext context, ReactionController reactions,
    ReactionTarget target) async {
  FocusScope.of(context).unfocus();
  final session = reactions.sessionRevision;
  await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReactorListSheet(reactions: reactions, target: target));
  // Visible-list counts never replace the existing aggregate/legacy summary.
  if (context.mounted &&
      session == reactions.sessionRevision &&
      reactions.userId != null &&
      !reactions.busy(target)) {
    await reactions.refresh(target);
  }
}

class ReactorListSheet extends StatefulWidget {
  final ReactionController reactions;
  final ReactionTarget target;
  const ReactorListSheet(
      {super.key, required this.reactions, required this.target});
  @override
  State<ReactorListSheet> createState() => _ReactorListSheetState();
}

class _ReactorListSheetState extends State<ReactorListSheet> {
  late final ReactorListController _list;
  final _scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    _list = ReactorListController(widget.reactions, widget.target);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _list.initialize();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _list.dispose();
    super.dispose();
  }

  Future<void> _profile(Reactor user) async {
    if (!_list.canRetry) return;
    await Navigator.of(context).pushNamed(
        user.userId == widget.reactions.userId ? '/profile' : '/public-profile',
        arguments: user.userId);
    if (mounted) await _list.refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: _list,
      builder: (context, _) {
        final summary = _list.summary;
        final types = ReactionType.values
            .where((t) => (summary?.counts[t] ?? 0) > 0)
            .toList();
        final selected = types.contains(_list.type) ? _list.type : null;
        return Material(
            color: CommunityTheme.of(context).surfaceColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            clipBehavior: Clip.antiAlias,
            child: SafeArea(
                top: false,
                child: SizedBox(
                    height: MediaQuery.sizeOf(context).height * .75,
                    child: Column(children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
                          child: Row(children: [
                            Expanded(
                                child: Text('Người đã bày tỏ cảm xúc',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: CommunityTheme.of(context)
                                            .textPrimaryColor))),
                            IconButton(
                                tooltip: 'Đóng',
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.close)),
                          ])),
                      if (summary != null)
                        DefaultTabController(
                            key: ValueKey(
                                '${types.map((t) => t.code).join(',')}/${selected?.code}'),
                            length: types.length + 1,
                            initialIndex: selected == null
                                ? 0
                                : types.indexOf(selected) + 1,
                            child: TabBar(
                                isScrollable: true,
                                tabAlignment: TabAlignment.start,
                                labelColor:
                                    CommunityTheme.of(context).primaryColor,
                                unselectedLabelColor: CommunityTheme.of(context)
                                    .textSecondaryColor,
                                onTap: (index) {
                                  if (_scroll.hasClients) _scroll.jumpTo(0);
                                  _list.select(
                                      index == 0 ? null : types[index - 1]);
                                },
                                tabs: [
                                  Tab(text: 'Tất cả (${summary.totalCount})'),
                                  for (final type in types)
                                    Tab(
                                        key: ValueKey(
                                            'reactor-tab-${type.code}'),
                                        child: Semantics(
                                            label:
                                                '${type.label} (${summary.counts[type]})',
                                            excludeSemantics: true,
                                            child: Text(
                                                '${type.emoji} ${summary.counts[type]}')))
                                ])),
                      if (_list.loading) const LinearProgressIndicator(),
                      Expanded(
                          child: RefreshIndicator(
                              onRefresh: _list.refresh,
                              child: ListView(
                                  controller: _scroll,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.only(bottom: 20),
                                  children: [
                                    if (_list.loading)
                                      const Padding(
                                          padding: EdgeInsets.all(24),
                                          child: Text(
                                              'Đang tải người bày tỏ cảm xúc…',
                                              textAlign: TextAlign.center))
                                    else if (_list.error != null)
                                      _error(_list.error!,
                                          _list.canRetry ? _list.refresh : null)
                                    else if (_list.items.isEmpty)
                                      const Padding(
                                          padding: EdgeInsets.all(24),
                                          child: Text('Chưa có cảm xúc nào.',
                                              textAlign: TextAlign.center))
                                    else
                                      for (final user in _list.items)
                                        ListTile(
                                            key: ValueKey(
                                                'reactor-${user.userId}'),
                                            leading: ProfileAvatar(
                                                displayName: user.displayName,
                                                avatarId: user.avatarUrl,
                                                backgroundColor:
                                                    CommunityTheme.of(context)
                                                        .primarySoft,
                                                foregroundColor:
                                                    CommunityTheme.of(context)
                                                        .primaryColor),
                                            title: Text(user.displayName,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    color:
                                                        CommunityTheme.of(context)
                                                            .textPrimaryColor)),
                                            trailing: Semantics(
                                                label: user.reactionType.label,
                                                excludeSemantics: true,
                                                child: Text(
                                                    user.reactionType.emoji,
                                                    style: const TextStyle(
                                                        fontSize: 24))),
                                            onTap: () => _profile(user)),
                                    if (_list.loadingMore)
                                      const Center(
                                          child: Padding(
                                              padding: EdgeInsets.all(16),
                                              child:
                                                  CircularProgressIndicator()))
                                    else if (_list.moreError != null)
                                      _error(_list.moreError!, _list.loadMore)
                                    else if (!_list.loading && _list.hasMore)
                                      Center(
                                          child: TextButton(
                                              onPressed: _list.loadMore,
                                              child: const Text('Xem thêm'))),
                                  ]))),
                    ]))));
      });

  Widget _error(String message, Future<void> Function()? retry) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Text(message,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: CommunityTheme.of(context).textSecondaryColor)),
        if (retry != null)
          TextButton(onPressed: retry, child: const Text('Thử lại')),
      ]));
}
