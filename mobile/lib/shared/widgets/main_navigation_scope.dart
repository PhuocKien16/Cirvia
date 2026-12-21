import 'package:flutter/material.dart';

/// Tracks the existing Navigator routes; it does not introduce another shell.
class MainNavigationObserver extends NavigatorObserver {
  final List<Route<dynamic>> _routes = [];
  static const _tabs = {0: '/feed', 1: '/search', 3: '/chat', 4: '/profile'};

  int get selectedIndex {
    for (final route in _routes.reversed) {
      final name = route.settings.name;
      if (name == '/chat-conversation') return 3;
      if (name == '/friends' || name == '/friend-requests') return 4;
      for (final entry in _tabs.entries) {
        if (entry.value == name) return entry.key;
      }
    }
    // A directly opened authenticated public profile starts in the Home context.
    return 0;
  }

  void openTab(int index) {
    final name = _tabs[index];
    final nav = navigator;
    if (name == null || nav == null) return;
    final existing = _routes.where((route) => route.settings.name == name);
    if (existing.isNotEmpty) {
      final destination = existing.last;
      nav.popUntil((route) => identical(route, destination));
      return;
    }
    final anchors = _routes.where((route) =>
        _tabs.containsValue(route.settings.name) ||
        route.settings.name == '/friends');
    final anchor = anchors.isEmpty ? null : anchors.last;
    // Drop transient profile/detail/conversation routes before changing tab.
    nav.pushNamedAndRemoveUntil(name, (route) => identical(route, anchor));
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute == null) {
        _routes.removeAt(index);
      } else {
        _routes[index] = newRoute;
      }
    }
  }
}

class MainNavigationScope extends InheritedWidget {
  final MainNavigationObserver navigation;
  const MainNavigationScope(
      {super.key, required this.navigation, required super.child});

  static MainNavigationObserver? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<MainNavigationScope>()
      ?.navigation;

  @override
  bool updateShouldNotify(MainNavigationScope oldWidget) =>
      navigation != oldWidget.navigation;
}
