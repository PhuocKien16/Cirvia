import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:cirvia_mobile/app/app.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/core/session/session_manager.dart';
import 'package:cirvia_mobile/features/auth/data/repositories/auth_api_repository.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/auth_controller.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:cirvia_mobile/features/settings/presentation/screens/settings_screen.dart';
import 'package:cirvia_mobile/features/settings/presentation/screens/account_information_screen.dart';
import 'package:cirvia_mobile/features/settings/presentation/screens/current_session_screen.dart';
import 'package:cirvia_mobile/features/settings/presentation/screens/about_cirvia_screen.dart';
import 'package:cirvia_mobile/features/settings/presentation/widgets/settings_section.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'profile_layout_test.dart' show ProfileHarness;
import 'support/auth_session_fixture.dart';

ThemeData settingsTheme() {
  final theme = AppTheme.lightTheme;
  return theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'SettingsTestRoboto'));
}

void settingsViewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  testWidgets(
      'Login form appears after local cleanup while remote logout still gates submissions',
      (tester) async {
    settingsViewport(tester, 430);
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final reply = Completer<http.Response>();
    h.server.intercept = (request) async =>
        request.url.path.endsWith('/auth/logout') ? reply.future : null;
    final logout = h.auth.logout();
    await tester.pumpWidget(MaterialApp(
        theme: settingsTheme(), home: LoginScreen(authController: h.auth)));
    await tester.pump(const Duration(milliseconds: 50));
    expect(h.auth.isClearingSession, isFalse);
    expect(h.auth.isLoggingOut, isTrue);
    expect(find.byKey(const ValueKey('login-email')), findsOneWidget);
    expect(find.text('Đang xác nhận đăng xuất với máy chủ…'), findsOneWidget);
    expect(await h.loginB(), isFalse);
    expect(h.server.calls('/auth/logout'), 1);
    reply.complete(http.Response('', 204));
    await logout;
    await tester.pumpAndSettle();
    expect(h.auth.isLoggingOut, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  setUpAll(() async {
    final config = File('.dart_tool/package_config.json').absolute;
    final packages =
        jsonDecode(await config.readAsString())['packages'] as List;
    final root = packages.singleWhere((p) => p['name'] == 'flutter')['rootUri']
        as String;
    final sdk = Directory.fromUri(config.uri.resolve(root)).parent.parent;
    final fonts = FontLoader('SettingsTestRoboto');
    for (final name in [
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf'
    ]) {
      fonts.addFont(Future.value(ByteData.sublistView(await File.fromUri(
              sdk.uri.resolve('bin/cache/artifacts/material_fonts/$name'))
          .readAsBytes())));
    }
    await fonts.load();
  });

  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'Settings and private account fit $width dp, ${scale * 100}% text, long name/email',
          (tester) async {
        settingsViewport(tester, width);
        final h = AuthTestHarness();
        addTearDown(h.dispose);
        h.server.users[1]!['displayName'] =
            'Nguyễn Hoàng Phương Anh với tên hiển thị dài';
        h.server.users[1]!['email'] =
            '${List.filled(5, 'sinhvien').join('.')}@cirvia.test';
        await h.auth.login(h.server.users[1]!['email'] as String, 'fixture');
        for (final page in [
          SettingsScreen(authController: h.auth),
          AccountInformationScreen(authController: h.auth),
          CurrentSessionScreen(authController: h.auth),
          const AboutCirviaScreen()
        ]) {
          await tester.pumpWidget(MaterialApp(
              theme: settingsTheme(),
              home: MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                  child: page)));
          await tester.pumpAndSettle();
          if (page is SettingsScreen) {
            for (final label in [
              'Thông tin cá nhân',
              'Đổi mật khẩu',
              'Bảo mật tài khoản',
              'Danh sách bạn bè',
              'Tài khoản đã chặn',
              'Giới thiệu Cirvia',
              'Đăng xuất'
            ]) {
              final row = find.widgetWithText(SettingsTile, label);
              await tester.scrollUntilVisible(row, 100);
              await tester.pumpAndSettle();
              expect(row, findsOneWidget);
              final rect = tester.getRect(row);
              expect(rect.width, lessThanOrEqualTo(width));
              expect(rect.height, greaterThanOrEqualTo(48));
            }
          }
          if (page is AccountInformationScreen) {
            expect(find.text(h.server.users[1]!['email'] as String),
                findsOneWidget);
          }
          expect(find.textContaining('fixture-session-'), findsNothing);
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  testWidgets(
      'own Profile gear opens Settings; public Profile has no account entry',
      (tester) async {
    final own = ProfileHarness();
    await own.mount(tester, 360);
    await tester.tap(find.byTooltip('Cài đặt & quyền riêng tư'));
    await tester.pumpAndSettle();
    expect(own.routes.last.name, '/settings');
    await tester.pumpWidget(const SizedBox());
    final other = ProfileHarness(public: true);
    await other.mount(tester, 430);
    expect(find.byTooltip('Cài đặt & quyền riêng tư'), findsNothing);
    expect(find.text('a@cirvia.test'), findsNothing);
  });

  testWidgets(
      'every Settings tile uses a real supported route and Edit return refreshes identity',
      (tester) async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final routes = <RouteSettings>[];
    await tester.pumpWidget(MaterialApp(
        theme: settingsTheme(),
        home: SettingsScreen(authController: h.auth),
        onGenerateRoute: (settings) {
          routes.add(settings);
          return MaterialPageRoute(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () {
                        h.server.users[1]!['displayName'] = 'Tên sau chỉnh sửa';
                        Navigator.of(context).pop(true);
                      },
                      child: const Text('Quay lại'))));
        }));
    for (final entry in [
      ('Thông tin cá nhân', '/edit-profile'),
      ('Bảo mật tài khoản', '/current-session'),
      ('Danh sách bạn bè', '/friends'),
      ('Đổi mật khẩu', '/change-password'),
      ('Tài khoản đã chặn', '/blocked-users'),
      ('Giới thiệu Cirvia', '/about-cirvia'),
    ]) {
      final tile = find.widgetWithText(SettingsTile, entry.$1);
      // Align the full touch target below the app bar before tapping after scrolling back up.
      await Scrollable.ensureVisible(tester.element(tile), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(tile.hitTestable(), findsOneWidget);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(routes.last.name, entry.$2);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(find.text('Tên sau chỉnh sửa'), -250);
    await tester.pumpAndSettle();
    expect(find.text('Tên sau chỉnh sửa'), findsOneWidget);
    expect(h.server.calls('/auth/me'), greaterThanOrEqualTo(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'private account loading, failure, retry and Edit return use /auth/me',
      (tester) async {
    settingsViewport(tester, 360);
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final reply = Completer<http.Response>();
    h.server.intercept =
        (r) async => r.url.path.endsWith('/auth/me') ? reply.future : null;
    await tester.pumpWidget(MaterialApp(
        theme: settingsTheme(),
        home: AccountInformationScreen(authController: h.auth),
        onGenerateRoute: (settings) {
          expect(settings.name, '/edit-profile');
          return MaterialPageRoute(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () {
                        h.server.users[1]!['displayName'] =
                            'Thông tin đã cập nhật';
                        Navigator.of(context).pop(true);
                      },
                      child: const Text('Lưu hồ sơ'))));
        }));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    reply.complete(http.Response(
        '{"message":"Máy chủ tạm thời không khả dụng"}', 503,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    await tester.pumpAndSettle();
    expect(find.text('Máy chủ tạm thời không khả dụng'), findsOneWidget);
    expect(h.auth.isAuthenticated, isTrue);
    h.server.intercept = null;
    h.server.users[1]!.remove('createdAt');
    await tester.ensureVisible(find.text('Thử lại'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('a@cirvia.test'), findsOneWidget);
    expect(find.text('Chưa có thông tin'), findsOneWidget);
    await tester.ensureVisible(find.text('Chỉnh sửa hồ sơ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chỉnh sửa hồ sơ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu hồ sơ'));
    await tester.pumpAndSettle();
    expect(find.text('Thông tin đã cập nhật'), findsNWidgets(2));
    expect(h.server.requests.where((r) => r.url.path.contains('/users/')),
        isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty account is honest and retry does not fabricate identity',
      (tester) async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: settingsTheme(),
        home: AccountInformationScreen(authController: h.auth)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chưa có thông tin tài khoản'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.text('a@cirvia.test'), findsNothing);
  });

  testWidgets(
      'session checks are real; About exposes metadata fallback and functioning licenses',
      (tester) async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    await tester.pumpWidget(MaterialApp(
        theme: settingsTheme(),
        home: CurrentSessionScreen(authController: h.auth)));
    await tester.pumpAndSettle();
    expect(find.text('Thiết bị này'), findsOneWidget);
    expect(find.text('Đã đăng nhập'), findsOneWidget);
    expect(h.server.calls('/auth/me'), 1);
    await tester.tap(find.text('Kiểm tra phiên'));
    await tester.pumpAndSettle();
    expect(h.server.calls('/auth/me'), 2);
    await tester.pumpWidget(
        MaterialApp(theme: settingsTheme(), home: const AboutCirviaScreen()));
    await tester.pumpAndSettle();
    expect(
        find.textContaining(AboutCirviaScreen.version.isEmpty
            ? 'Chưa có thông tin phiên bản'
            : 'Phiên bản ${AboutCirviaScreen.version}'),
        findsOneWidget);
    await tester.tap(find.text('Giấy phép phần mềm'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  RouteFactory routesFor(AuthController auth, List<String?> routes) =>
      (settings) {
        routes.add(settings.name);
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => settings.name == '/login'
                ? LoginScreen(authController: auth)
                : SettingsScreen(authController: auth));
      };

  testWidgets(
      'cancel keeps session; confirm clears stack; relaunch stays on Login',
      (tester) async {
    settingsViewport(tester, 360);
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final routes = <String?>[];
    await tester.pumpWidget(CirviaApp(
        authController: h.auth,
        initialRoute: '/settings',
        routeFactory: routesFor(h.auth, routes)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Đăng xuất'));
    await tester.tap(find.text('Đăng xuất'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(h.auth.isAuthenticated, isTrue);
    expect(h.server.calls('/auth/logout'), 0);
    await tester.tap(find.text('Đăng xuất'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng xuất'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(h.server.calls('/auth/logout'), 1);
    expect(await h.sessions.getToken(), isNull);
    expect(
        tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
        tester
            .widgetList<TextFormField>(find.byType(TextFormField))
            .every((field) => field.controller!.text.isEmpty),
        isTrue);
    await tester.pumpWidget(const SizedBox());
    final fresh = AuthController(
        authRepository: AuthApiRepository(h.api),
        sessionManager: SessionManager(storage: h.storage),
        apiClient: h.api);
    addTearDown(fresh.dispose);
    await tester.pumpWidget(
        CirviaApp(authController: fresh, routeFactory: routesFor(fresh, [])));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(fresh.isAuthenticated, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'concurrent invalid responses navigate to Login once; offline resume retains a valid session',
      (tester) async {
    settingsViewport(tester, 360);
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final routes = <String?>[];
    await tester.pumpWidget(CirviaApp(
        authController: h.auth,
        initialRoute: '/settings',
        routeFactory: routesFor(h.auth, routes)));
    await tester.pumpAndSettle();
    h.server.intercept = (_) async => throw const SocketException('offline');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(h.auth.isAuthenticated, isTrue);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(await h.sessions.getToken(), isNotNull);
    h.server.intercept = (r) async =>
        r.url.path.contains('/invalid') ? http.Response('', 401) : null;
    final failures = List.generate(
        3,
        (i) => expectLater(
            h.api.get('/invalid-$i'), throwsA(isA<ApiException>())));
    await tester.pumpAndSettle();
    await Future.wait(failures);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(routes.where((name) => name == '/login'), hasLength(1));
    expect(
        tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
  });

  testWidgets(
      'protected settings/account routes cannot open without credentials',
      (tester) async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    final routes = <String?>[];
    await tester.pumpWidget(CirviaApp(
        authController: h.auth,
        initialRoute: '/account-information',
        routeFactory: routesFor(h.auth, routes)));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AccountInformationScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(routes,
        isEmpty); // The boundary handles it before any private route builder.
    expect(h.server.requests, isEmpty);
  });
}
