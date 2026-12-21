import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/register_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/registration_otp_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/widgets/auth_layout.dart';
import 'package:cirvia_mobile/features/auth/presentation/widgets/auth_otp_field.dart';
import 'package:cirvia_mobile/shared/widgets/cirvia_wordmark.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'auth_registration_test.dart' show RegistrationFixture;
import 'password_recovery_test.dart'
    show RecoveryFixture, recoveryApp, loadRecoveryTestFont;
import 'support/auth_session_fixture.dart';

void main() {
  setUpAll(loadRecoveryTestFont);
  void viewport(WidgetTester tester, double width) {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final keyboard in [0.0, 280.0]) {
        testWidgets(
            'D8 six auth states fit $width text=$scale keyboard=$keyboard',
            (tester) async {
          viewport(tester, width);
          final auth = AuthTestHarness();
          addTearDown(auth.dispose);
          for (final state in [
            'login',
            'register',
            'registration-otp',
            'forgot',
            'recovery-otp',
            'reset'
          ]) {
            final reg = RegistrationFixture();
            final recovery = RecoveryFixture();
            if (state == 'registration-otp') await reg.register();
            if (state == 'recovery-otp') {
              await recovery.controller.request('owner@cirvia.test');
            }
            if (state == 'reset') await recovery.reachPassword();
            final Widget page = switch (state) {
              'login' => LoginScreen(authController: auth.auth),
              'register' => RegisterScreen(controller: reg.controller),
              'registration-otp' =>
                RegistrationOtpScreen(controller: reg.controller),
              _ => ForgotPasswordScreen(controller: recovery.controller),
            };
            await tester.pumpWidget(
                recoveryApp(page, scale: scale, keyboard: keyboard));
            await tester.pumpAndSettle();
            if (state == 'login' || state == 'register') {
              expect(find.byType(CirviaWordmark), findsOneWidget);
              expect(find.text('irvia'), findsOneWidget);
              expect(
                  (tester.getCenter(find.byType(CirviaWordmark)).dx - width / 2)
                      .abs(),
                  lessThan(1));
              expect(find.text('Cirvia'), findsNothing);
            }
            final label = switch (state) {
              'login' => 'Đăng nhập',
              'register' => 'Đăng ký',
              'registration-otp' => 'Xác nhận',
              'forgot' => 'Gửi mã xác thực',
              'recovery-otp' => 'Xác nhận mã',
              _ => 'Đặt lại mật khẩu'
            };
            final button = find.widgetWithText(ElevatedButton, label);
            await tester.ensureVisible(button);
            await tester.pumpAndSettle();
            final rect = tester.getRect(button);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(width));
            expect(rect.height, greaterThanOrEqualTo(48));
            expect(Theme.of(tester.element(button)).colorScheme.primary,
                CommunityTheme.primaryColor);
            if (state.endsWith('otp')) {
              for (var i = 0; i < 6; i++) {
                expect(
                    find.byKey(ValueKey('auth-otp-cell-$i')), findsOneWidget);
              }
              expect(find.byType(TextFormField), findsOneWidget);
            }
            expect(tester.takeException(), isNull, reason: state);
            await tester.pumpWidget(const SizedBox.shrink());
            if (state != 'register') reg.controller.dispose();
            if (!['forgot', 'recovery-otp', 'reset'].contains(state)) {
              recovery.controller.dispose();
            }
          }
        });
      }
    }
  }
  testWidgets(
      'OTP full paste, numeric filter and deletion use one editing value',
      (tester) async {
    viewport(tester, 360);
    final text = TextEditingController();
    addTearDown(text.dispose);
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(recoveryApp(AuthLayout(
        useAuthTheme: true,
        children: [Form(key: form, child: AuthOtpField(controller: text))])));
    await tester.enterText(find.byType(TextFormField), '12a34567');
    await tester.pumpAndSettle();
    expect(text.text, '123456');
    expect(form.currentState!.validate(), isTrue);
    final active =
        tester.widget<Container>(find.byKey(const ValueKey('auth-otp-cell-5')));
    expect(((active.decoration! as BoxDecoration).border! as Border).top.color,
        CommunityTheme.primaryColor);
    tester.testTextInput.updateEditingValue(const TextEditingValue(
        text: '12345', selection: TextSelection.collapsed(offset: 5)));
    await tester.pump();
    expect(text.text, '12345');
    expect(form.currentState!.validate(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Vui lòng nhập đủ 6 chữ số'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  if (const bool.fromEnvironment('CAPTURE_D8_PREVIEWS')) {
    for (final width in [360.0, 393.0, 430.0]) {
      for (final state in ['registration-otp', 'recovery-otp', 'reset']) {
        testWidgets('capture D8 $state widget fixture $width', (tester) async {
          viewport(tester, width);
          final reg = RegistrationFixture();
          final recovery = RecoveryFixture();
          if (state == 'registration-otp') await reg.register();
          if (state == 'recovery-otp') {
            await recovery.controller.request('owner@cirvia.test');
          }
          if (state == 'reset') await recovery.reachPassword();
          final boundary = GlobalKey();
          final Widget page = state == 'registration-otp'
              ? RegistrationOtpScreen(controller: reg.controller)
              : ForgotPasswordScreen(controller: recovery.controller);
          await tester.pumpWidget(
              RepaintBoundary(key: boundary, child: recoveryApp(page)));
          await tester.pumpAndSettle();
          final render = boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final picture = await render.toImage(pixelRatio: 2);
            final bytes =
                await picture.toByteData(format: ui.ImageByteFormat.png);
            await File(
                    '../project/docs/reports/assets/d8/after-widget-$state-${width.toInt()}.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            picture.dispose();
          });
          await tester.pumpWidget(const SizedBox.shrink());
          reg.controller.dispose();
          if (state == 'registration-otp') recovery.controller.dispose();
        });
      }
    }
  }
}
