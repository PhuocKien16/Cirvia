import 'package:flutter/material.dart';
import '../theme/cirvia_icons.dart';
import '../theme/community_theme.dart';
import 'chat_unread_scope.dart';

class BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onCreateTap;
  const BottomNavBar(
      {super.key,
      required this.currentIndex,
      required this.onTap,
      required this.onCreateTap});

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: SizedBox(
          height: 88,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
                top: 24,
                left: 0,
                right: 0,
                height: 64,
                child: DecoratedBox(
                    key: const ValueKey('main-nav-surface'),
                    decoration: BoxDecoration(
                        color: colors.surfaceColor,
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                            color: colors.dark
                                ? colors.borderColor
                                : colors.borderSoftColor),
                        boxShadow: [
                          BoxShadow(
                              color: colors.dark
                                  ? const Color(0x42000000)
                                  : const Color(0x140F172A),
                              blurRadius: 22,
                              offset: const Offset(0, 6))
                        ]),
                    child: Row(children: [
                      _item(context, 0, CirviaIcons.home, CirviaIcons.homeFill,
                          'Trang chủ'),
                      _item(context, 1, CirviaIcons.discover,
                          CirviaIcons.discoverFill, 'Khám phá'),
                      const Expanded(child: SizedBox()),
                      _item(context, 3, CirviaIcons.messages,
                          CirviaIcons.messagesFill, 'Tin nhắn',
                          unread: ChatUnreadScope.countOf(context)),
                      _item(context, 4, CirviaIcons.profile,
                          CirviaIcons.profileFill, 'Cá nhân'),
                    ]))),
            Align(
                alignment: Alignment.topCenter,
                child: Semantics(
                    label: 'Tạo bài viết',
                    button: true,
                    child: Tooltip(
                        message: 'Tạo bài viết',
                        child: Container(
                            decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                      color: Color(0x3D2563EB),
                                      blurRadius: 16,
                                      offset: Offset(0, 6))
                                ]),
                            child: Material(
                                color: CommunityTheme.brandBlue,
                                shape: CircleBorder(
                                    side: BorderSide(
                                        color: colors.surfaceColor, width: 3)),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                    key: const ValueKey('main-nav-create'),
                                    customBorder: const CircleBorder(),
                                    onTap: onCreateTap,
                                    child: const SizedBox(
                                        width: 60,
                                        height: 60,
                                        child: Icon(CirviaIcons.create,
                                            color: Colors.white,
                                            size: 28)))))))),
          ])),
    );
  }

  Widget _item(BuildContext context, int index, IconData outline,
      IconData filled, String label,
      {int? unread}) {
    final colors = CommunityTheme.of(context);
    final selected = currentIndex == index;
    return Expanded(
        child: Semantics(
            selected: selected,
            child: Center(
                child: IconButton(
                    key: ValueKey('main-nav-$index'),
                    tooltip: label,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: () => onTap(index),
                    icon: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        width: 48,
                        height: 38,
                        decoration: BoxDecoration(
                            color: selected
                                ? (colors.dark
                                    ? colors.primarySoft
                                    : colors.primaryTint)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16)),
                        child: Center(
                            child: Badge(
                                isLabelVisible: (unread ?? 0) > 0,
                                backgroundColor: CommunityTheme.brandBlue,
                                label: Text((unread ?? 0) > 99
                                    ? '99+'
                                    : '${unread ?? 0}'),
                                child: Icon(selected ? filled : outline,
                                    size: 24,
                                    color: selected
                                        ? colors.primaryColor
                                        : colors.textSecondaryColor))))))));
  }
}
