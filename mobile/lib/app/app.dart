import 'dart:async';
import 'package:flutter/material.dart';
import '../features/auth/presentation/controllers/auth_controller.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../shared/theme/app_theme.dart';
import '../shared/theme/theme_controller.dart';
import '../shared/widgets/chat_unread_scope.dart';
import '../shared/widgets/main_navigation_scope.dart';
import '../features/chat/presentation/widgets/post_share_scope.dart';
import '../features/chat/presentation/controllers/post_share_controller.dart';
import '../features/reactions/presentation/reaction_scope.dart';
import 'di/service_locator.dart';
import 'router/app_router.dart';

class CirviaApp extends StatefulWidget {
  final AuthController? authController;
  final RouteFactory? routeFactory;
  final GlobalKey<NavigatorState>? navigatorKey;
  final String initialRoute;
  final ThemeController? themeController;
  const CirviaApp(
      {super.key,
      this.authController,
      this.routeFactory,
      this.navigatorKey,
      this.themeController,
      this.initialRoute = '/login'});

  @override
  State<CirviaApp> createState() => _CirviaAppState();
}

class _CirviaAppState extends State<CirviaApp> with WidgetsBindingObserver {
  late final GlobalKey<NavigatorState> _navigator;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _mainNavigation = MainNavigationObserver();
  late final ThemeController _appearance;
  late final AuthController _auth;
  late bool _wasAuthenticated;
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _navigator = widget.navigatorKey ?? GlobalKey<NavigatorState>();
    _auth = widget.authController ?? ServiceLocator().authController;
    _appearance =
        widget.themeController ?? ThemeController(LocalThemePreferenceStore());
    _appearance.addListener(_appearanceChanged);
    _wasAuthenticated = _auth.isAuthenticated;
    _auth.addListener(_sessionChanged);
    WidgetsBinding.instance.addObserver(this);
    if (widget.authController == null) {
      final push = ServiceLocator().pushController;
      push.askPermission = () async {
        await WidgetsBinding.instance.endOfFrame;
        final context = _navigator.currentContext;
        if (!mounted ||
            !_auth.isAuthenticated ||
            context == null ||
            !context.mounted) {
          return false;
        }
        return await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                      title: const Text('Bật thông báo Cirvia?'),
                      content: const Text(
                          'Nhận lời mời kết bạn, cảm xúc, tin nhắn mới và kết quả khiếu nại khi bạn rời ứng dụng. Bạn có thể đổi lựa chọn trong Cài đặt.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Để sau')),
                        FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Bật thông báo')),
                      ],
                    )) ??
            false;
      };
      push.navigate = (destination) async {
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || !_auth.isAuthenticated) return;
        unawaited(_navigator.currentState
            ?.pushNamed(destination.route, arguments: destination.arguments));
      };
      push.showNotice = (text) {
        if (mounted) {
          _messenger.currentState?.showSnackBar(SnackBar(content: Text(text)));
        }
      };
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(push.openPending());
          unawaited(push.offerPermission());
        }
      });
    }
  }

  void _appearanceChanged() {
    if (mounted) setState(() {});
  }

  void _sessionChanged() {
    final authenticated = _auth.isAuthenticated;
    final ended = _wasAuthenticated && !authenticated;
    _wasAuthenticated = authenticated;
    if (!ended || _redirectScheduled) return;
    _redirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _redirectScheduled = false;
      if (!mounted || _auth.isAuthenticated) return;
      _messenger.currentState?.clearSnackBars();
      _navigator.currentState?.pushNamedAndRemoveUntil('/login', (_) => false);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.authController == null) {
      ServiceLocator().pushController.synchronize();
    }
    if (widget.authController == null) {
      ServiceLocator()
          .chatInboxController
          .setActive(state == AppLifecycleState.resumed);
    }
    if (state == AppLifecycleState.resumed && _auth.isAuthenticated) {
      unawaited(_auth.refreshCurrentUser().catchError((Object _) {}));
    }
  }

  Route<dynamic> _route(RouteSettings settings) {
    final public = settings.name == '/login' ||
        settings.name == '/register' ||
        settings.name == '/forgot-password';
    if (!public && !_auth.isAuthenticated) {
      return MaterialPageRoute(
        settings: const RouteSettings(name: '/login'),
        builder: (_) => LoginScreen(authController: _auth),
      );
    }
    return (widget.routeFactory ?? AppRouter.onGenerateRoute)(settings) ??
        MaterialPageRoute(builder: (_) => LoginScreen(authController: _auth));
  }

  @override
  Widget build(BuildContext context) {
    final app = ThemeModeScope(
        controller: _appearance,
        child: MainNavigationScope(
            navigation: _mainNavigation,
            child: MaterialApp(
              title: 'Cirvia',
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: _appearance.mode,
              builder: (context, child) => AnnotatedRegion(
                  value: AppTheme.overlay(Theme.of(context).brightness),
                  child: child!),
              navigatorKey: _navigator,
              navigatorObservers: [_mainNavigation],
              scaffoldMessengerKey: _messenger,
              initialRoute: widget.initialRoute,
              // Start with one route: no hidden Login/Feed beneath the initial page.
              onGenerateInitialRoutes: (name) =>
                  [_route(RouteSettings(name: name))],
              onGenerateRoute: _route,
              debugShowCheckedModeBanner: false,
            )));
    return widget.authController != null
        ? app
        : ChatUnreadScope(
            unread: ServiceLocator().chatInboxController.unreadTotal,
            child: ReactionScope(
                controller: ServiceLocator().reactionController,
                child: PostShareScope(
                    create: (postId) => PostShareController(
                        postId,
                        ServiceLocator().friendsRepository,
                        ServiceLocator().chatInboxController,
                        ServiceLocator().chatRepository),
                    child: app)));
  }

  @override
  void dispose() {
    if (widget.authController == null) {
      ServiceLocator().pushController.navigate = null;
      ServiceLocator().pushController.showNotice = null;
      ServiceLocator().pushController.askPermission = null;
    }
    _appearance.removeListener(_appearanceChanged);
    if (widget.themeController == null) _appearance.dispose();
    _auth.removeListener(_sessionChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
