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
import 'package:cirvia_mobile/features/auth/data/repositories/auth_api_repository.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/registration_controller.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/register_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/registration_otp_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'support/auth_session_fixture.dart';

class RegistrationFixture {
  DateTime now = DateTime.utc(2026, 11, 14, 10);
  final requests = <http.Request>[];
  Future<http.Response?> Function(http.Request)? intercept;
  late final ApiClient api = ApiClient(client: MockClient(send));
  late final repository = AuthApiRepository(api);
  late final controller = RegistrationController(repository, now: () => now);
  Map<String, Object> get receipt => {
        'registrationId': 'ce9ad2ed-4c58-4aba-8000-000000000001',
        'maskedEmail': 'a***@cirvia.test',
        'serverTime': now.toIso8601String(),
        'expiresAt': now.add(const Duration(minutes: 5)).toIso8601String(),
        'resendAvailableAt':
            now.add(const Duration(seconds: 60)).toIso8601String(),
        'message': 'Nếu email đủ điều kiện, mã xác thực đã được gửi.',
      };
  Future<http.Response> send(http.Request request) async {
    requests.add(request);
    final override = await intercept?.call(request);
    if (override != null) return override;
    final path = request.url.path;
    if (path.endsWith('/register') || path.endsWith('/resend-otp')) {
      return http.Response(
          jsonEncode(receipt), path.endsWith('/register') ? 202 : 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    if (path.endsWith('/verify')) {
      final valid = (jsonDecode(request.body) as Map)['otp'] == '000042';
      return http.Response(
          jsonEncode(valid
              ? {'status': 'ACTIVE'}
              : {
                  'code': 'OTP_INVALID',
                  'message': 'Mã xác thực không hợp lệ.'
                }),
          valid ? 200 : 400,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    return http.Response('{}', 404);
  }

  Future<bool> register() => controller.register(
      email: 'a@cirvia.test',
      password: 'Test-password!',
      displayName: 'Tên kiểm thử');
}

ThemeData authTheme() {
  final theme = AppTheme.lightTheme;
  return theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'AuthTestRoboto'),
      appBarTheme: theme.appBarTheme.copyWith(
          titleTextStyle: theme.appBarTheme.titleTextStyle
              ?.copyWith(fontFamily: 'AuthTestRoboto')),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: theme.elevatedButtonTheme.style?.copyWith(
              textStyle: WidgetStatePropertyAll(theme
                  .elevatedButtonTheme.style?.textStyle
                  ?.resolve({})?.copyWith(fontFamily: 'AuthTestRoboto')))));
}

void viewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 850);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Widget app(Widget child,
        {double keyboard = 0,
        double scale = 1,
        Map<String, WidgetBuilder> routes = const {}}) =>
    MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: authTheme(),
        home: child,
        routes: routes,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                viewInsets: EdgeInsets.only(bottom: keyboard)),
            child: child!));

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final config = File('.dart_tool/package_config.json').absolute;
    final packages =
        jsonDecode(await config.readAsString())['packages'] as List;
    final root = packages.singleWhere((p) => p['name'] == 'flutter')['rootUri']
        as String;
    final sdk = Directory.fromUri(config.uri.resolve(root)).parent.parent;
    final fonts = FontLoader('AuthTestRoboto');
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
    final icons = FontLoader('MaterialIcons');
    icons.addFont(Future.value(ByteData.sublistView(await File.fromUri(sdk.uri
            .resolve(
                'bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))
        .readAsBytes())));
    await icons.load();
  });

  test(
      'register and resend only create temporary challenges; verify never logs in',
      () async {
    final fixture = RegistrationFixture();
    addTearDown(fixture.controller.dispose);
    expect(await fixture.register(), isTrue);
    expect(fixture.controller.challenge!.maskedEmail, 'a***@cirvia.test');
    expect(fixture.controller.resendSeconds, 60);
    expect(await fixture.controller.resend(), isFalse);
    fixture.now = fixture.now.add(const Duration(seconds: 61));
    expect(await fixture.controller.resend(), isTrue);
    expect(fixture.controller.resendSeconds, 60);
    expect(await fixture.controller.verify('000042'), isTrue);
    expect(
        fixture.requests.where((r) => r.url.path.endsWith('/login')), isEmpty);
  });

  test(
      'OTP endpoints omit bearer and a public 401 does not expire an existing session',
      () async {
    final fixture = RegistrationFixture();
    addTearDown(fixture.controller.dispose);
    fixture.api.setAuthToken('test-fixture-bearer');
    int invalidations = 0;
    fixture.api.onAuthenticationFailure = () async {
      invalidations++;
    };
    await fixture.register();
    fixture.intercept = (request) async => request.url.path.endsWith('/verify')
        ? http.Response(
            '{"code":"OTP_INVALID","message":"Mã không hợp lệ."}', 401,
            headers: {'content-type': 'application/json; charset=utf-8'})
        : null;
    expect(await fixture.controller.verify('000042'), isFalse);
    fixture.now = fixture.now.add(const Duration(seconds: 61));
    await fixture.controller.resend();
    expect(
        fixture.requests.every((r) => !r.headers.containsKey('Authorization')),
        isTrue);
    expect(invalidations, 0);
  });

  test('server Retry-After updates countdown and failures remain errors',
      () async {
    final fixture = RegistrationFixture();
    addTearDown(fixture.controller.dispose);
    await fixture.register();
    fixture.now = fixture.now.add(const Duration(seconds: 61));
    fixture.intercept = (_) async => http.Response(
            '{"code":"REGISTRATION_RATE_LIMIT","message":"Vui lòng chờ."}', 429,
            headers: {
              'retry-after': '120',
              'content-type': 'application/json; charset=utf-8'
            });
    expect(await fixture.controller.resend(), isFalse);
    expect(fixture.controller.resendSeconds, 120);
    expect(fixture.controller.error, 'Vui lòng chờ.');
  });

  test(
      'duplicate registration is coalesced and disposed completion cannot notify',
      () async {
    final fixture = RegistrationFixture();
    final reply = Completer<http.Response>();
    fixture.intercept = (_) => reply.future;
    final first = fixture.register();
    expect(await fixture.register(), isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(fixture.requests.length, 1);
    fixture.controller.dispose();
    reply.complete(http.Response(jsonEncode(fixture.receipt), 202,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    expect(await first, isFalse);
  });

  test(
      'Remember OFF holds only a process session; restart and logout have no persisted credentials',
      () async {
    final harness = AuthTestHarness();
    addTearDown(harness.dispose);
    expect(
        await harness.auth
            .login('a@cirvia.test', 'fixture-password', rememberMe: false),
        isTrue);
    expect(harness.auth.isAuthenticated, isTrue);
    expect(harness.auth.hasStoredSession, isFalse);
    expect(await harness.sessions.getToken(), isNull);
    final fresh =
        AuthTestHarness(storage: harness.storage, server: harness.server);
    addTearDown(fresh.dispose);
    expect(await fresh.auth.restoreSession(), isFalse);
    expect(fresh.auth.currentUser, isNull);
    await harness.auth.logout();
    expect(await harness.sessions.getToken(), isNull);
  });

  test('Remember ON restores a verified session; logout still removes it',
      () async {
    final harness = AuthTestHarness();
    addTearDown(harness.dispose);
    expect(
        await harness.auth
            .login('a@cirvia.test', 'fixture-password', rememberMe: true),
        isTrue);
    expect(await harness.sessions.getToken(), isNotNull);
    final fresh =
        AuthTestHarness(storage: harness.storage, server: harness.server);
    addTearDown(fresh.dispose);
    expect(await fresh.auth.restoreSession(), isTrue);
    await fresh.auth.logout();
    expect(await fresh.sessions.getToken(), isNull);
  });

  testWidgets(
      'Login eye preserves text and selection; remember defaults OFF; failed login keeps input',
      (tester) async {
    final harness = AuthTestHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(app(LoginScreen(authController: harness.auth)));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    await tester.enterText(
        find.byType(TextFormField).at(0), 'wrong@cirvia.test');
    await tester.enterText(find.byType(TextFormField).at(1), 'test-password');
    final field = tester.widget<EditableText>(find.byType(EditableText).at(1));
    field.controller.selection =
        const TextSelection(baseOffset: 2, extentOffset: 5);
    await tester.tap(find.byTooltip('Hiện mật khẩu'));
    await tester.pump();
    final visible =
        tester.widget<EditableText>(find.byType(EditableText).at(1));
    expect(visible.obscureText, isFalse);
    expect(visible.controller.text, 'test-password');
    expect(visible.controller.selection,
        const TextSelection(baseOffset: 2, extentOffset: 5));
    expect(visible.enableSuggestions, isFalse);
    expect(visible.autocorrect, isFalse);
    expect(harness.server.calls('/auth/login'), 0);
    await tapText(tester, 'Đăng nhập');
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(0))
            .controller
            .text,
        'wrong@cirvia.test');
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(1))
            .controller
            .text,
        'test-password');
  });

  testWidgets(
      'Register eyes are independent, field validation is Vietnamese, no premature API',
      (tester) async {
    final fixture = RegistrationFixture();
    await tester
        .pumpWidget(app(RegisterScreen(controller: fixture.controller)));
    await tester.enterText(find.byType(TextFormField).at(2), 'test-password');
    await tester.enterText(
        find.byType(TextFormField).at(3), 'different-password');
    await tester.ensureVisible(find.byTooltip('Hiện mật khẩu'));
    await tester.tap(find.byTooltip('Hiện mật khẩu'));
    await tester.pump();
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(2))
            .obscureText,
        isFalse);
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(3))
            .obscureText,
        isTrue);
    await tester.ensureVisible(find.byTooltip('Hiện xác nhận mật khẩu'));
    await tester.tap(find.byTooltip('Hiện xác nhận mật khẩu'));
    await tester.pump();
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(3))
            .obscureText,
        isFalse);
    await tapText(tester, 'Đăng ký');
    expect(find.text('Vui lòng nhập tên hiển thị'), findsOneWidget);
    expect(find.text('Vui lòng nhập email'), findsOneWidget);
    expect(find.text('Mật khẩu xác nhận chưa khớp'), findsOneWidget);
    expect(fixture.requests, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Register -> OTP supports whole paste with zero prefix, wrong/retry, success -> Login',
      (tester) async {
    final fixture = RegistrationFixture();
    await tester.pumpWidget(
        app(RegisterScreen(controller: fixture.controller), routes: {
      '/login': (_) => const Scaffold(body: Text('Login destination')),
    }));
    final fields = find.byType(TextFormField);
    for (final entry in [
      'Tên kiểm thử',
      'a@cirvia.test',
      'test-password',
      'test-password'
    ].indexed) {
      await tester.ensureVisible(fields.at(entry.$1));
      await tester.enterText(fields.at(entry.$1), entry.$2);
    }
    await tapText(tester, 'Đăng ký');
    expect(find.byType(RegistrationOtpScreen), findsOneWidget);
    expect(find.text('a***@cirvia.test'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '999999');
    await tapText(tester, 'Xác nhận');
    expect(find.textContaining('không hợp lệ'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '000042');
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).last)
            .controller
            .text,
        '000042');
    await tapText(tester, 'Xác nhận');
    expect(find.text('Login destination'), findsOneWidget);
    expect(
        fixture.requests.where((r) => r.url.path.endsWith('/login')), isEmpty);
  });

  testWidgets('mail failure never opens OTP; duplicate submit is disabled',
      (tester) async {
    final fixture = RegistrationFixture();
    final reply = Completer<http.Response>();
    fixture.intercept = (_) => reply.future;
    await tester
        .pumpWidget(app(RegisterScreen(controller: fixture.controller)));
    for (final entry in [
      'Tên kiểm thử',
      'a@cirvia.test',
      'test-password',
      'test-password'
    ].indexed) {
      await tester.enterText(find.byType(TextFormField).at(entry.$1), entry.$2);
    }
    await tester.ensureVisible(find.text('Đăng ký'));
    await tester.tap(find.text('Đăng ký'));
    await tester.pump();
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull);
    reply.complete(http.Response(
        '{"code":"MAIL_UNAVAILABLE","message":"Chưa thể gửi email xác thực."}',
        503,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    await tester.pumpAndSettle();
    expect(find.byType(RegistrationOtpScreen), findsNothing);
    expect(find.text('Chưa thể gửi email xác thực.'), findsOneWidget);
    expect(fixture.requests.length, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('slow registration mail still opens OTP and offers login',
      (tester) async {
    final fixture = RegistrationFixture();
    final reply = Completer<http.Response>();
    fixture.intercept = (_) => reply.future;
    await tester.pumpWidget(
        app(RegisterScreen(controller: fixture.controller), routes: {
      '/login': (_) => const Scaffold(body: Text('Login destination')),
    }));
    for (final entry in [
      'Tên kiểm thử',
      'a@cirvia.test',
      'test-password',
      'test-password'
    ].indexed) {
      await tester.enterText(find.byType(TextFormField).at(entry.$1), entry.$2);
    }
    await tester.ensureVisible(find.text('Đăng ký'));
    await tester.tap(find.text('Đăng ký'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(fixture.controller.isBusy, isTrue);
    expect(fixture.controller.error, isNull);
    expect(fixture.requests, hasLength(1));
    reply.complete(http.Response(jsonEncode(fixture.receipt), 202,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    await tester.pumpAndSettle();
    expect(find.byType(RegistrationOtpScreen), findsOneWidget);
    expect(
        find.text('Nhập mã xác thực gồm 6 chữ số được gửi đến email của bạn.'),
        findsOneWidget);
    await tapText(tester, 'Đã có tài khoản? Đăng nhập');
    expect(find.text('Login destination'), findsOneWidget);
  });

  testWidgets('registration timeout releases loading and ignores late receipt',
      (tester) async {
    final fixture = RegistrationFixture();
    final reply = Completer<http.Response>();
    fixture.intercept = (_) => reply.future;
    await tester
        .pumpWidget(app(RegisterScreen(controller: fixture.controller)));
    for (final entry in [
      'Tên kiểm thử',
      'a@cirvia.test',
      'test-password',
      'test-password'
    ].indexed) {
      await tester.enterText(find.byType(TextFormField).at(entry.$1), entry.$2);
    }
    await tester.ensureVisible(find.text('Đăng ký'));
    await tester.tap(find.text('Đăng ký'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 44));
    expect(fixture.controller.isBusy, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(fixture.controller.isBusy, isFalse);
    expect(find.textContaining('chờ mã cũ hết hạn (5 phút)'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull);
    reply.complete(http.Response(jsonEncode(fixture.receipt), 202,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    await tester.pumpAndSettle();
    expect(fixture.controller.challenge, isNull);
    expect(find.byType(RegistrationOtpScreen), findsNothing);
  });

  testWidgets('resending registration mail allows a slow SMTP response',
      (tester) async {
    final fixture = RegistrationFixture();
    expect(await fixture.register(), isTrue);
    fixture.now = fixture.now.add(const Duration(seconds: 61));
    final reply = Completer<http.Response>();
    fixture.intercept = (_) => reply.future;
    await tester
        .pumpWidget(app(RegistrationOtpScreen(controller: fixture.controller)));
    await tester.ensureVisible(find.text('Gửi lại mã'));
    await tester.tap(find.text('Gửi lại mã'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(fixture.controller.isBusy, isTrue);
    expect(fixture.controller.error, isNull);
    expect(fixture.requests, hasLength(2));
    reply.complete(http.Response(jsonEncode(fixture.receipt), 200,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    await tester.pumpAndSettle();
    expect(fixture.controller.isBusy, isFalse);
    expect(fixture.controller.resendSeconds, 60);
    await tester.pumpWidget(const SizedBox.shrink());
    fixture.controller.dispose();
  });

  testWidgets('ordinary API calls retain their fifteen second timeout',
      (tester) async {
    final reply = Completer<http.Response>();
    final client = ApiClient(client: MockClient((_) => reply.future));
    final expectation = expectLater(
        client.get('/health'),
        throwsA(isA<ApiException>()
            .having((error) => error.code, 'code', 'NETWORK_TIMEOUT')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 16));
    await expectation;
    reply.complete(http.Response('{"status":"UP"}', 200));
    await tester.pump();
  });

  testWidgets(
      'logout notice is consumed once and absent on the next Login mount',
      (tester) async {
    final harness = AuthTestHarness();
    addTearDown(harness.dispose);
    await harness.loginA();
    await harness.auth.logout();
    await tester.pumpWidget(app(LoginScreen(authController: harness.auth)));
    await tester.pumpAndSettle();
    expect(find.text('Bạn đã đăng xuất.'), findsOneWidget);
    expect(harness.auth.sessionNotice, isNull);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app(LoginScreen(authController: harness.auth)));
    await tester.pumpAndSettle();
    expect(find.text('Bạn đã đăng xuất.'), findsNothing);
  });

  if (const bool.fromEnvironment('CAPTURE_AUTH_PREVIEWS')) {
    for (final width in [360.0, 430.0]) {
      testWidgets('capture OTP widget preview at $width (test fixture only)',
          (tester) async {
        viewport(tester, width);
        tester.view.physicalSize = Size(width, 800);
        final fixture = RegistrationFixture();
        await fixture.register();
        final boundary = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(
            key: boundary,
            child: app(RegistrationOtpScreen(controller: fixture.controller))));
        await tester.pumpAndSettle();
        final render = boundary.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final picture = await render.toImage(pixelRatio: 3);
          final bytes =
              await picture.toByteData(format: ui.ImageByteFormat.png);
          final file = File(
              '../project/docs/reports/assets/task16-email-otp-auth/otp-widget-test-${width.toInt()}.png');
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          picture.dispose();
        });
        await tester.pumpWidget(const SizedBox.shrink());
        fixture.controller.dispose();
      });
    }
  }

  for (final width in [360.0, 430.0, 900.0]) {
    for (final keyboard in [0.0, 300.0]) {
      testWidgets(
          'auth layouts fit width=$width keyboard=$keyboard at text 130%',
          (tester) async {
        viewport(tester, width);
        final harness = AuthTestHarness();
        addTearDown(harness.dispose);
        await tester.pumpWidget(app(LoginScreen(authController: harness.auth),
            scale: 1.3, keyboard: keyboard));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Đăng nhập').last);
        expect(tester.takeException(), isNull);
        final fixture = RegistrationFixture();
        await tester.pumpWidget(app(
            RegisterScreen(controller: fixture.controller),
            scale: 1.3,
            keyboard: keyboard));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Đăng ký'));
        expect(tester.takeException(), isNull);
        final otp = RegistrationFixture();
        await otp.register();
        await tester.pumpWidget(app(
            RegistrationOtpScreen(controller: otp.controller),
            scale: 1.3,
            keyboard: keyboard));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Xác nhận'));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        otp.controller.dispose();
      });
    }
  }
}
