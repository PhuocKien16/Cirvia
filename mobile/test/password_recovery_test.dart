import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/auth/data/repositories/password_api_repository.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/password_recovery_controller.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:cirvia_mobile/app/app.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'support/auth_session_fixture.dart';

class RecoveryFixture {
  DateTime now = DateTime.utc(2026, 11, 15, 2);
  final requests = <http.Request>[];
  Future<http.Response?> Function(http.Request)? intercept;
  int completions = 0;
  late final api = ApiClient(client: MockClient(send));
  late final repository = PasswordApiRepository(api);
  late final controller = PasswordRecoveryController(repository,
      now: () => now,
      onPasswordReset: () async {
        completions++;
      });
  static const requestId = 'c2718000-0000-4000-8000-000000000001';
  static final grant = 'pr_${'A' * 43}';
  Map<String, dynamic> get receipt => {
        'requestId': requestId,
        'serverTime': now.toIso8601String(),
        'expiresAt': now.add(const Duration(minutes: 5)).toIso8601String(),
        'resendAvailableAt':
            now.add(const Duration(seconds: 60)).toIso8601String(),
        'message':
            'Yêu cầu đã được tiếp nhận. Nếu email đủ điều kiện, bạn sẽ nhận được mã.'
      };
  Future<http.Response> send(http.Request request) async {
    requests.add(request);
    final override = await intercept?.call(request);
    if (override != null) return override;
    final path = request.url.path;
    Object? body = {};
    int status = 404;
    if (path.endsWith('/forgot') || path.endsWith('/resend')) {
      body = receipt;
      status = 202;
    }
    if (path.endsWith('/verify')) {
      final valid = (jsonDecode(request.body) as Map)['otp'] == '000042';
      status = valid ? 200 : 400;
      body = valid
          ? {
              'resetToken': grant,
              'serverTime': now.toIso8601String(),
              'expiresAt': now.add(const Duration(minutes: 5)).toIso8601String()
            }
          : {
              'code': 'PASSWORD_RESET_INVALID',
              'message': 'Mã xác thực không hợp lệ.'
            };
    }
    if (path.endsWith('/reset')) {
      status = 204;
      body = null;
    }
    return http.Response(body == null ? '' : jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});
  }

  Future<void> reachPassword() async {
    expect(await controller.request('owner@cirvia.test'), isTrue);
    expect(await controller.verify('000042'), isTrue);
  }
}

ThemeData recoveryTheme() {
  final theme = AppTheme.lightTheme;
  return theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'RecoveryTestRoboto'),
      appBarTheme: theme.appBarTheme.copyWith(
          titleTextStyle: theme.appBarTheme.titleTextStyle
              ?.copyWith(fontFamily: 'RecoveryTestRoboto')),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: theme.elevatedButtonTheme.style?.copyWith(
              textStyle: WidgetStatePropertyAll(theme
                  .elevatedButtonTheme.style?.textStyle
                  ?.resolve({})?.copyWith(fontFamily: 'RecoveryTestRoboto')))));
}

Widget recoveryApp(Widget child,
        {double scale = 1,
        double keyboard = 0,
        Map<String, WidgetBuilder> routes = const {}}) =>
    MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: recoveryTheme(),
        home: child,
        routes: routes,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                viewInsets: EdgeInsets.only(bottom: keyboard)),
            child: child!));
Future<void> tapRecovery(WidgetTester tester, String label) async {
  final primary = find.widgetWithText(ElevatedButton, label);
  final target = primary.evaluate().isNotEmpty
      ? primary.last
      : find.widgetWithText(TextButton, label).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> capturePasswordWidget(
    WidgetTester tester, Widget screen, double width, String name) async {
  tester.view.physicalSize = Size(width, 850);
  tester.view.devicePixelRatio = 1;
  addTearDown(() => tester.view.resetPhysicalSize());
  addTearDown(() => tester.view.resetDevicePixelRatio());
  final boundary = GlobalKey();
  await tester
      .pumpWidget(RepaintBoundary(key: boundary, child: recoveryApp(screen)));
  await tester.pumpAndSettle();
  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final picture = await render.toImage(pixelRatio: 3);
    final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
    final file = File(
        '../project/docs/reports/assets/task17-18-password/$name-widget-${width.toInt()}.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    picture.dispose();
  });
  await tester.pumpWidget(const SizedBox.shrink());
}

Future<void> loadRecoveryTestFont() async {
  final config = File('.dart_tool/package_config.json').absolute;
  final packages = jsonDecode(await config.readAsString())['packages'] as List;
  final root =
      packages.singleWhere((p) => p['name'] == 'flutter')['rootUri'] as String;
  final sdk = Directory.fromUri(config.uri.resolve(root)).parent.parent;
  final loader = FontLoader('RecoveryTestRoboto');
  for (final name in [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf'
  ]) {
    loader.addFont(File('${sdk.path}/bin/cache/artifacts/material_fonts/$name')
        .readAsBytes()
        .then((bytes) => ByteData.sublistView(bytes)));
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons');
  icons.addFont(File(
          '${sdk.path}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
      .readAsBytes()
      .then((bytes) => ByteData.sublistView(bytes)));
  await icons.load();
}

void main() {
  setUpAll(loadRecoveryTestFont);

  if (const bool.fromEnvironment('CAPTURE_PASSWORD_PREVIEWS')) {
    for (final width in [360.0, 430.0]) {
      for (final step in PasswordRecoveryStep.values.take(3)) {
        testWidgets('capture recovery $step at $width (widget fixture only)',
            (tester) async {
          final fixture = RecoveryFixture();
          if (step != PasswordRecoveryStep.email) {
            await fixture.controller.request('owner@cirvia.test');
          }
          if (step == PasswordRecoveryStep.password) {
            await fixture.controller.verify('000042');
          }
          final name = step == PasswordRecoveryStep.email
              ? 'forgot'
              : step == PasswordRecoveryStep.code
                  ? 'recovery-otp'
                  : 'reset';
          await capturePasswordWidget(
              tester,
              ForgotPasswordScreen(controller: fixture.controller),
              width,
              name);
        });
      }
    }
  }

  test(
      'anonymous requests normalize email, omit bearer and require a server grant before reset',
      () async {
    final fixture = RecoveryFixture();
    fixture.api.setAuthToken('old-fixture-jwt');
    expect(await fixture.controller.reset('Updated-password!'), isFalse);
    expect(fixture.requests, isEmpty);
    expect(await fixture.controller.request(' OWNER@Cirvia.Test '), isTrue);
    expect(
        jsonDecode(fixture.requests.first.body)['email'], 'owner@cirvia.test');
    expect(fixture.controller.maskedEmail, 'o***@cirvia.test');
    expect(await fixture.controller.verify('999999'), isFalse);
    expect(fixture.controller.step, PasswordRecoveryStep.code);
    expect(await fixture.controller.verify('000042'), isTrue);
    expect(await fixture.controller.reset('Updated-password!'), isTrue);
    expect(fixture.completions, 1);
    expect(fixture.controller.step, PasswordRecoveryStep.completed);
    for (final request in fixture.requests) {
      expect(request.headers.containsKey('Authorization'), isFalse);
    }
    final payload = jsonDecode(fixture.requests.last.body) as Map;
    expect(payload.keys, unorderedEquals(['resetToken', 'newPassword']));
    expect(payload['resetToken'], RecoveryFixture.grant);
    fixture.controller.dispose();
  });

  test('cooldown and Retry-After are enforced and back/edit discards the grant',
      () async {
    final fixture = RecoveryFixture();
    await fixture.controller.request('owner@cirvia.test');
    expect(fixture.controller.resendSeconds, 60);
    expect(await fixture.controller.resend(), isFalse);
    fixture.now = fixture.now.add(const Duration(seconds: 61));
    fixture.intercept = (_) async => http.Response(
            jsonEncode({
              'code': 'PASSWORD_RESET_COOLDOWN',
              'message': 'Vui lòng chờ.'
            }),
            429,
            headers: {
              'retry-after': '120',
              'content-type': 'application/json; charset=utf-8'
            });
    expect(await fixture.controller.resend(), isFalse);
    expect(fixture.controller.resendSeconds, 120);
    fixture.intercept = null;
    expect(await fixture.controller.verify('000042'), isTrue);
    fixture.controller.editEmail();
    expect(await fixture.controller.reset('Updated-password!'), isFalse);
    expect(fixture.controller.step, PasswordRecoveryStep.email);
    fixture.controller.dispose();
  });

  test(
      'expired local grant cannot submit and disposal discards a late grant response',
      () async {
    final fixture = RecoveryFixture();
    await fixture.reachPassword();
    fixture.now = fixture.now.add(const Duration(minutes: 5));
    expect(fixture.controller.grantExpired, isTrue);
    expect(await fixture.controller.reset('Updated-password!'), isFalse);
    fixture.controller.dispose();
    final late = RecoveryFixture();
    await late.controller.request('owner@cirvia.test');
    final reply = Completer<http.Response>();
    late.intercept = (_) => reply.future;
    final pending = late.controller.verify('000042');
    await Future<void>.delayed(Duration.zero);
    late.controller.dispose();
    reply.complete(http.Response(
        jsonEncode({
          'resetToken': RecoveryFixture.grant,
          'serverTime': late.now.toIso8601String(),
          'expiresAt':
              late.now.add(const Duration(minutes: 5)).toIso8601String()
        }),
        200));
    expect(await pending, isFalse);
    expect(late.completions, 0);
  });

  test('duplicate requests and transport failures do not advance the flow',
      () async {
    final fixture = RecoveryFixture();
    final reply = Completer<http.Response>();
    fixture.intercept = (_) => reply.future;
    final pending = fixture.controller.request('owner@cirvia.test');
    expect(await fixture.controller.request('owner@cirvia.test'), isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(fixture.requests.length, 1);
    reply.complete(http.Response(
        jsonEncode({
          'code': 'PASSWORD_RECOVERY_UNAVAILABLE',
          'message': 'Dịch vụ chưa sẵn sàng.'
        }),
        503,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    expect(await pending, isFalse);
    expect(fixture.controller.step, PasswordRecoveryStep.email);
    fixture.intercept =
        (_) async => throw const SocketException('test offline');
    expect(await fixture.controller.request('owner@cirvia.test'), isFalse);
    expect(fixture.controller.error, contains('kết nối'));
    expect(fixture.completions, 0);
    fixture.controller.dispose();
  });

  test(
      'successful reset clears a persisted pre-login session and emits a sign-in-again notice',
      () async {
    final original = AuthTestHarness();
    addTearDown(original.dispose);
    await original.auth
        .login('a@cirvia.test', 'fixture-password', rememberMe: true);
    final fresh =
        AuthTestHarness(storage: original.storage, server: original.server);
    addTearDown(fresh.dispose);
    expect(await fresh.sessions.getToken(), isNotNull);
    await fresh.auth.completePasswordUpdate();
    expect(await fresh.sessions.getToken(), isNull);
    expect(fresh.auth.isAuthenticated, isFalse);
    expect(
        fresh.auth.takeSessionNotice(), contains('Mật khẩu đã được cập nhật'));
    expect(fresh.auth.takeSessionNotice(), isNull);
  });

  testWidgets('email -> OTP paste -> independent eyes -> reset -> fresh Login',
      (tester) async {
    final fixture = RecoveryFixture();
    await tester.pumpWidget(recoveryApp(
        ForgotPasswordScreen(controller: fixture.controller),
        routes: {
          '/login': (_) => const Scaffold(body: Text('Fresh Login destination'))
        }));
    await tapRecovery(tester, 'Gửi mã xác thực');
    expect(find.text('Vui lòng nhập email'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'owner@cirvia.test');
    await tapRecovery(tester, 'Gửi mã xác thực');
    expect(find.textContaining('Nếu email đủ điều kiện'), findsOneWidget);
    expect(find.textContaining('Đã gửi mã'), findsNothing);
    await tester.enterText(find.byType(TextFormField), '000042');
    await tapRecovery(tester, 'Xác nhận mã');
    await tester.enterText(
        find.byType(TextFormField).at(0), 'Updated-password!');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'Different-password!');
    await tapRecovery(tester, 'Đặt lại mật khẩu');
    expect(find.text('Mật khẩu xác nhận chưa khớp'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Hiện mật khẩu mới'));
    await tester.tap(find.byTooltip('Hiện mật khẩu mới'));
    await tester.pump();
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(0))
            .obscureText,
        isFalse);
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(1))
            .obscureText,
        isTrue);
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(0))
            .controller
            .text,
        'Updated-password!');
    await tester.ensureVisible(find.byTooltip('Hiện xác nhận mật khẩu mới'));
    await tester.tap(find.byTooltip('Hiện xác nhận mật khẩu mới'));
    await tester.pump();
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(1))
            .obscureText,
        isFalse);
    await tester.enterText(
        find.byType(TextFormField).at(1), 'Updated-password!');
    await tapRecovery(tester, 'Đặt lại mật khẩu');
    expect(find.text('Fresh Login destination'), findsOneWidget);
    expect(fixture.completions, 1);
  });

  testWidgets('forgot-password entry remains public and Login link navigates',
      (tester) async {
    final harness = AuthTestHarness();
    addTearDown(harness.dispose);
    final fixture = RecoveryFixture();
    await tester.pumpWidget(CirviaApp(
        authController: harness.auth,
        initialRoute: '/forgot-password',
        routeFactory: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (_) =>
                ForgotPasswordScreen(controller: fixture.controller))));
    await tester.pumpAndSettle();
    expect(find.text('Gửi mã xác thực'), findsOneWidget);
    await tester.pumpWidget(
        recoveryApp(LoginScreen(authController: harness.auth), routes: {
      '/forgot-password': (_) =>
          const Scaffold(body: Text('Recovery destination'))
    }));
    await tester.pumpAndSettle();
    await tapRecovery(tester, 'Quên mật khẩu?');
    expect(find.text('Recovery destination'), findsOneWidget);
  });

  for (final width in [360.0, 430.0, 900.0]) {
    for (final keyboard in [0.0, 300.0]) {
      testWidgets(
          'recovery forms fit width=$width keyboard=$keyboard text=130%',
          (tester) async {
        tester.view.physicalSize = Size(width, 850);
        tester.view.devicePixelRatio = 1;
        addTearDown(() => tester.view.resetPhysicalSize());
        addTearDown(() => tester.view.resetDevicePixelRatio());
        for (final step in PasswordRecoveryStep.values.take(3)) {
          final fixture = RecoveryFixture();
          if (step != PasswordRecoveryStep.email) {
            await fixture.controller.request('owner@cirvia.test');
          }
          if (step == PasswordRecoveryStep.password) {
            await fixture.controller.verify('000042');
          }
          await tester.pumpWidget(recoveryApp(
              ForgotPasswordScreen(controller: fixture.controller),
              scale: 1.3,
              keyboard: keyboard));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Quay lại đăng nhập'));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }
  }
}
