import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../controllers/friend_notification_controller.dart';

class NotificationBell extends StatefulWidget {
  final FriendNotificationController controller;
  final Color? foregroundColor;
  const NotificationBell(
      {super.key, required this.controller, this.foregroundColor});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _active = true;
  bool _visible = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_active && _visible) {
        widget.controller.loadCount();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    if (visible && !_visible && _active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _visible && _active) widget.controller.loadCount();
      });
    }
    _visible = visible;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active && _visible) widget.controller.loadCount(force: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final count = widget.controller.unreadCount;
        final label = widget.controller.countError != null
            ? 'Thông báo — chưa cập nhật được'
            : count == null
                ? 'Thông báo'
                : 'Thông báo, $count chưa đọc';
        final colors = AppTheme.of(context);
        return IconButton(
            tooltip: label,
            style: IconButton.styleFrom(
                backgroundColor: colors.elevatedSurfaceColor,
                minimumSize: const Size(40, 40)),
            onPressed: () => Navigator.of(context).pushNamed('/notifications'),
            icon: Badge(
                backgroundColor: colors.errorColor,
                textColor: Colors.white,
                isLabelVisible: count != null && count > 0,
                label:
                    Text(count != null && count > 99 ? '99+' : '${count ?? 0}'),
                child: Icon(CirviaIcons.notification,
                    color: widget.foregroundColor ?? colors.textPrimaryColor,
                    size: 21)));
      });
}
