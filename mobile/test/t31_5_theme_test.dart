import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cirvia_mobile/app/app.dart';
import 'package:cirvia_mobile/features/auth/presentation/widgets/auth_scope.dart';
import 'package:cirvia_mobile/features/settings/presentation/screens/settings_screen.dart';
import 'package:cirvia_mobile/features/settings/presentation/widgets/settings_page.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'package:cirvia_mobile/shared/theme/theme_controller.dart';
import 'package:cirvia_mobile/shared/widgets/community_page.dart';
import 'profile_layout_test.dart' show LayoutAuth;

class ThemeStoreFixture implements ThemePreferenceStore {
  String? value;
  bool fail = false;
  int writes = 0;
  Completer<void>? gate;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String mode) async {
    writes++;
    if (gate != null) await gate!.future;
    if (fail) throw Exception('disk unavailable');
    value = mode;
  }
}

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
}

void main() {
  test(
      'local preference uses a separate key, restores all modes, preserves other settings',
      () async {
    SharedPreferences.setMockInitialValues({'existing-setting': 'keep'});
    final store = LocalThemePreferenceStore();
    for (final mode in ThemeMode.values) {
      final controller = await ThemeController.restore(store);
      await controller.select(mode);
      final restored = await ThemeController.restore(store);
      expect(restored.mode, mode);
      expect(
          (await SharedPreferences.getInstance()).getString('existing-setting'),
          'keep');
      controller.dispose();
      restored.dispose();
    }
  });

  test(
      'unknown saved value falls back to System; write failure is retryable and locks duplicate writes',
      () async {
    final store = ThemeStoreFixture()..value = 'invalid';
    final controller = await ThemeController.restore(store);
    expect(controller.mode, ThemeMode.system);
    store.fail = true;
    store.gate = Completer<void>();
    final saving = controller.select(ThemeMode.dark);
    expect(controller.mode, ThemeMode.dark);
    expect(controller.saving, isTrue);
    await controller.select(ThemeMode.light);
    expect(store.writes, 1);
    store.gate!.complete();
    await saving;
    expect(controller.error, isNotNull);
    store.fail = false;
    await controller.select(ThemeMode.dark);
    expect(controller.error, isNull);
    expect(store.value, 'dark');
    controller.dispose();
  });

  for (final brightness in Brightness.values) {
    test(
        'semantic colors are readable in $brightness and retain Electric Blue actions',
        () {
      final c = CommunityTheme.colors(brightness);
      expect(contrast(c.textPrimaryColor, c.surfaceColor),
          greaterThanOrEqualTo(4.5));
      expect(contrast(c.textSecondaryColor, c.surfaceColor),
          greaterThanOrEqualTo(4.5));
      expect(contrast(c.primaryColor, c.surfaceColor), greaterThanOrEqualTo(3));
      expect(contrast(CommunityTheme.onBrand, CommunityTheme.brandBlue),
          greaterThanOrEqualTo(4.5));
      final theme = brightness == Brightness.dark
          ? AppTheme.darkTheme
          : AppTheme.lightTheme;
      expect(theme.filledButtonTheme.style!.backgroundColor!.resolve({}),
          const Color(0xFF2563EB));
      final overlay = AppTheme.overlay(brightness);
      expect(overlay.statusBarIconBrightness,
          brightness == Brightness.dark ? Brightness.light : Brightness.dark);
      expect(overlay.systemNavigationBarIconBrightness,
          overlay.statusBarIconBrightness);
    });
    for (final page in ['Community', 'Auth', 'Settings']) {
      testWidgets(
          '$page scope respects global $brightness for surfaces, inputs and dialogs',
          (tester) async {
        ThemeData? captured;
        Widget content(BuildContext context) {
          captured = Theme.of(context);
          return Scaffold(
              appBar: AppBar(title: const Text('Page')),
              body: Column(children: [
                const TextField(),
                FilledButton(
                    onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) =>
                            const AlertDialog(title: Text('Dialog'))),
                    child: const Text('Open'))
              ]));
        }

        await tester.pumpWidget(MaterialApp(
            theme: brightness == Brightness.dark
                ? AppTheme.darkTheme
                : AppTheme.lightTheme,
            home: switch (page) {
              'Auth' => AuthScope(builder: content),
              'Settings' => SettingsPage(builder: content),
              _ => CommunityPage(builder: content)
            }));
        final c = CommunityTheme.colors(brightness);
        expect(captured!.brightness, brightness);
        expect(captured!.scaffoldBackgroundColor, c.backgroundColor);
        expect(captured!.inputDecorationTheme.fillColor, c.surfaceColor);
        expect(captured!.textTheme.bodyMedium!.color, c.textPrimaryColor);
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final dialogTheme = Theme.of(tester.element(find.byType(AlertDialog)));
        expect(dialogTheme.dialogTheme.backgroundColor, c.surfaceColor);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      'System follows OS changes; explicit modes override OS without replacing navigator or session',
      (tester) async {
    final auth = LayoutAuth();
    final store = ThemeStoreFixture();
    final controller = ThemeController(store);
    final nav = GlobalKey<NavigatorState>();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(CirviaApp(
        authController: auth,
        themeController: controller,
        navigatorKey: nav,
        initialRoute: '/feed',
        routeFactory: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (_) => Builder(
                builder: (context) => Scaffold(
                    body: Text(Theme.of(context).brightness.name,
                        key: const ValueKey('resolved-brightness')))))));
    await tester.pumpAndSettle();
    final original = nav.currentState;
    expect(find.text('light'), findsOneWidget);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(find.text('dark'), findsOneWidget);
    await controller.select(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(find.text('light'), findsOneWidget);
    await controller.select(ThemeMode.system);
    await tester.pumpAndSettle();
    expect(find.text('dark'), findsOneWidget);
    expect(nav.currentState, same(original));
    expect(auth.isAuthenticated, isTrue);
    expect(auth.refreshes, 0);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    auth.dispose();
  });

  testWidgets(
      'Settings appearance selector updates itself immediately and preserves scroll/session',
      (tester) async {
    tester.view.physicalSize = const Size(360, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final auth = LayoutAuth(), store = ThemeStoreFixture();
    final controller = ThemeController(store);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(CirviaApp(
        authController: auth,
        themeController: controller,
        navigatorKey: nav,
        initialRoute: '/settings',
        routeFactory: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (_) => SettingsScreen(authController: auth))));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Giao diện'));
    await tester.pumpAndSettle();
    final scrollable = tester.state<ScrollableState>(find
        .descendant(
            of: find.byKey(const ValueKey('settings-list')),
            matching: find.byType(Scrollable))
        .first);
    final offset = scrollable.position.pixels;
    await tester.tap(find.text('Giao diện'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('appearance-dark')));
    await tester.pumpAndSettle();
    expect(controller.mode, ThemeMode.dark);
    expect(store.value, 'dark');
    expect(
        Theme.of(tester.element(find.byKey(const ValueKey('appearance-dark'))))
            .brightness,
        Brightness.dark);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, offset);
    expect(auth.isAuthenticated, isTrue);
    expect(auth.refreshes, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    auth.dispose();
  });
}
