import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:cirvia_mobile/app/app.dart';
import 'package:cirvia_mobile/features/auth/data/repositories/password_api_repository.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/change_password_controller.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/change_password_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/login_screen.dart';
import 'support/auth_session_fixture.dart';
import 'password_recovery_test.dart'
    show recoveryApp, tapRecovery, loadRecoveryTestFont, capturePasswordWidget;

void acceptChanges(AuthTestHarness harness) {
  harness.server.intercept = (request) async {
    if (!request.url.path.endsWith('/auth/password/change')) return null;
    final body = jsonDecode(request.body) as Map;
    if (body['currentPassword'] != 'test-fixture-password') {
      return http.Response(
          jsonEncode({
            'code': 'CURRENT_PASSWORD_INVALID',
            'message': 'Mật khẩu hiện tại không đúng.'
          }),
          400,
          headers: {'content-type': 'application/json; charset=utf-8'});
    }
    final token = request.headers['Authorization']?.replaceFirst('Bearer ', '');
    final owner = harness.server.tokens[token];
    harness.server.revoked.addAll(harness.server.tokens.entries
        .where((e) => e.value == owner)
        .map((e) => e.key));
    return http.Response('', 204);
  };
}

void main() {
  setUpAll(loadRecoveryTestFont);

  if (const bool.fromEnvironment('CAPTURE_PASSWORD_PREVIEWS')) {
    for (final width in [360.0, 430.0]) {
      testWidgets('capture change form at $width (widget fixture only)',
          (tester) async {
        final h = AuthTestHarness();
        addTearDown(h.dispose);
        await h.loginA();
        await capturePasswordWidget(
            tester,
            ChangePasswordScreen(
                controller: ChangePasswordController(
                    PasswordApiRepository(h.api), h.auth)),
            width,
            'change');
      });
    }
  }

  test(
      'change sends current/new only with bearer, then erases secure session and private caches',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    acceptChanges(h);
    final token = await h.sessions.getToken();
    final clears = h.clears;
    final controller =
        ChangePasswordController(PasswordApiRepository(h.api), h.auth);
    addTearDown(controller.dispose);
    expect(
        await controller.change('test-fixture-password', 'Updated-password!'),
        isTrue);
    final request = h.server.requests
        .singleWhere((r) => r.url.path.endsWith('/password/change'));
    expect(request.headers['Authorization'], 'Bearer $token');
    expect((jsonDecode(request.body) as Map).keys,
        unorderedEquals(['currentPassword', 'newPassword']));
    expect(h.server.revoked, contains(token));
    expect(await h.sessions.getToken(), isNull);
    expect(h.auth.isAuthenticated, isFalse);
    expect(h.clears, clears + 1);
    expect(h.server.calls('/auth/logout'), 0);
    expect(h.auth.takeSessionNotice(), contains('Mật khẩu đã được cập nhật'));
    expect(h.auth.takeSessionNotice(), isNull);
  });

  test(
      'incorrect current password and offline errors keep the session and allow retry',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    acceptChanges(h);
    final token = await h.sessions.getToken();
    final clears = h.clears;
    final controller =
        ChangePasswordController(PasswordApiRepository(h.api), h.auth);
    addTearDown(controller.dispose);
    expect(
        await controller.change('wrong-current', 'Updated-password!'), isFalse);
    expect(controller.error, 'Mật khẩu hiện tại không đúng.');
    expect(h.auth.isAuthenticated, isTrue);
    h.server.intercept = (request) async {
      if (request.url.path.endsWith('/password/change')) {
        throw const SocketException('test offline');
      }
      return null;
    };
    expect(
        await controller.change('test-fixture-password', 'Updated-password!'),
        isFalse);
    expect(controller.error, contains('kết nối'));
    expect(await h.sessions.getToken(), token);
    expect(h.clears, clears);
  });

  test('401 clears an invalid session and anonymous controllers cannot submit',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    final anonymous =
        ChangePasswordController(PasswordApiRepository(h.api), h.auth);
    addTearDown(anonymous.dispose);
    expect(await anonymous.change('test-fixture-password', 'Updated-password!'),
        isFalse);
    expect(h.server.calls('/auth/password/change'), 0);
    await h.loginA();
    final controller =
        ChangePasswordController(PasswordApiRepository(h.api), h.auth);
    addTearDown(controller.dispose);
    h.server.intercept = (r) async =>
        r.url.path.endsWith('/password/change') ? http.Response('', 401) : null;
    expect(
        await controller.change('test-fixture-password', 'Updated-password!'),
        isFalse);
    expect(h.auth.isAuthenticated, isFalse);
    expect(await h.sessions.getToken(), isNull);
  });

  test('duplicate submits coalesce and late response for A cannot sign out B',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final reply = Completer<http.Response>();
    h.server.intercept = (r) async =>
        r.url.path.endsWith('/password/change') ? reply.future : null;
    final controller =
        ChangePasswordController(PasswordApiRepository(h.api), h.auth);
    addTearDown(controller.dispose);
    final pending =
        controller.change('test-fixture-password', 'Updated-password!');
    expect(
        await controller.change('test-fixture-password', 'Updated-password!'),
        isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(h.server.calls('/password/change'), 1);
    await h.loginB();
    final tokenB = await h.sessions.getToken();
    reply.complete(http.Response('', 204));
    expect(await pending, isFalse);
    expect(h.auth.currentUser?.id, 2);
    expect(await h.sessions.getToken(), tokenB);
    expect(controller.canSubmit, isFalse);
  });

  test(
      'confirmed server change still clears A if its screen was disposed while pending',
      () async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    final reply = Completer<http.Response>();
    h.server.intercept = (r) async =>
        r.url.path.endsWith('/password/change') ? reply.future : null;
    final controller =
        ChangePasswordController(PasswordApiRepository(h.api), h.auth);
    final pending =
        controller.change('test-fixture-password', 'Updated-password!');
    await Future<void>.delayed(Duration.zero);
    controller.dispose();
    reply.complete(http.Response('', 204));
    expect(await pending, isTrue);
    expect(await h.sessions.getToken(), isNull);
    expect(h.auth.isAuthenticated, isFalse);
  });

  testWidgets(
      'three eyes are independent, validation blocks equal/weak/nonmatching passwords, errors retain input',
      (tester) async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    acceptChanges(h);
    final controller =
        ChangePasswordController(PasswordApiRepository(h.api), h.auth);
    await tester
        .pumpWidget(recoveryApp(ChangePasswordScreen(controller: controller)));
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(0))
            .textInputAction,
        TextInputAction.next);
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(1))
            .textInputAction,
        TextInputAction.next);
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(2))
            .textInputAction,
        TextInputAction.done);
    await tapRecovery(tester, 'Cập nhật mật khẩu');
    expect(find.text('Vui lòng nhập mật khẩu hiện tại'), findsOneWidget);
    await tester.enterText(
        find.byType(TextFormField).at(0), 'test-fixture-password');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'test-fixture-password');
    await tester.enterText(
        find.byType(TextFormField).at(2), 'different-password');
    await tapRecovery(tester, 'Cập nhật mật khẩu');
    expect(
        find.text('Mật khẩu mới phải khác mật khẩu hiện tại'), findsOneWidget);
    expect(find.text('Mật khẩu xác nhận chưa khớp'), findsOneWidget);
    expect(h.server.calls('/password/change'), 0);
    for (final entry in [
      (0, 'Hiện mật khẩu hiện tại'),
      (1, 'Hiện mật khẩu mới'),
      (2, 'Hiện xác nhận mật khẩu mới')
    ]) {
      await tester.ensureVisible(find.byTooltip(entry.$2));
      await tester.tap(find.byTooltip(entry.$2));
      await tester.pump();
      final field =
          tester.widget<EditableText>(find.byType(EditableText).at(entry.$1));
      expect(field.obscureText, isFalse);
      expect(field.controller.text, isNotEmpty);
    }
    await tester.enterText(find.byType(TextFormField).at(0), 'wrong-current');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'Updated-password!');
    await tester.enterText(
        find.byType(TextFormField).at(2), 'Updated-password!');
    await tapRecovery(tester, 'Cập nhật mật khẩu');
    expect(find.text('Mật khẩu hiện tại không đúng.'), findsOneWidget);
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(1))
            .controller
            .text,
        'Updated-password!');
    expect(h.auth.isAuthenticated, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'successful change uses existing global session redirect to fresh Login once',
      (tester) async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await h.loginA();
    acceptChanges(h);
    final controller =
        ChangePasswordController(PasswordApiRepository(h.api), h.auth);
    final routes = <String?>[];
    await tester.pumpWidget(CirviaApp(
        authController: h.auth,
        initialRoute: '/change-password',
        routeFactory: (settings) {
          routes.add(settings.name);
          return MaterialPageRoute(
              settings: settings,
              builder: (_) => settings.name == '/change-password'
                  ? ChangePasswordScreen(controller: controller)
                  : LoginScreen(authController: h.auth));
        }));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextFormField).at(0), 'test-fixture-password');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'Updated-password!');
    await tester.enterText(
        find.byType(TextFormField).at(2), 'Updated-password!');
    await tapRecovery(tester, 'Cập nhật mật khẩu');
    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(routes.where((r) => r == '/login'), hasLength(1));
    expect(find.text('Mật khẩu đã được cập nhật. Vui lòng đăng nhập lại.'),
        findsOneWidget);
    expect(await h.sessions.getToken(), isNull);
    expect(find.byType(ChangePasswordScreen), findsNothing);
  });

  testWidgets('change-password route remains protected for anonymous users',
      (tester) async {
    final h = AuthTestHarness();
    addTearDown(h.dispose);
    await tester.pumpWidget(CirviaApp(
        authController: h.auth,
        initialRoute: '/change-password',
        routeFactory: (settings) {
          fail('Anonymous user reached a protected route');
        }));
    await tester.pumpAndSettle();
    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.text('Cập nhật mật khẩu'), findsNothing);
  });

  for (final width in [360.0, 430.0, 900.0]) {
    for (final keyboard in [0.0, 300.0]) {
      testWidgets('change form fits width=$width keyboard=$keyboard text=130%',
          (tester) async {
        tester.view.physicalSize = Size(width, 850);
        tester.view.devicePixelRatio = 1;
        addTearDown(() => tester.view.resetPhysicalSize());
        addTearDown(() => tester.view.resetDevicePixelRatio());
        final h = AuthTestHarness();
        addTearDown(h.dispose);
        await h.loginA();
        final controller =
            ChangePasswordController(PasswordApiRepository(h.api), h.auth);
        await tester.pumpWidget(recoveryApp(
            ChangePasswordScreen(controller: controller),
            scale: 1.3,
            keyboard: keyboard));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Cập nhật mật khẩu'));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
