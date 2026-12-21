import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/register_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:cirvia_mobile/features/auth/presentation/widgets/auth_layout.dart';
import 'package:cirvia_mobile/shared/widgets/cirvia_wordmark.dart';
import 'auth_registration_test.dart' show RegistrationFixture;
import 'password_recovery_test.dart'
    show RecoveryFixture, recoveryTheme, loadRecoveryTestFont;
import 'support/auth_session_fixture.dart';

void main() {
  setUpAll(loadRecoveryTestFont);
  for (final width in [360.0, 393.0, 430.0, 900.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final keyboard in [0.0, 280.0]) {
        testWidgets(
            'intro shares safe-area axis $width scale=$scale keyboard=$keyboard',
            (tester) async {
          tester.view.physicalSize = Size(width, 950);
          tester.view.devicePixelRatio = 1;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });
          final auth = AuthTestHarness();
          addTearDown(auth.dispose);
          const insets = EdgeInsets.fromLTRB(13, 24, 3, 16);
          final axis = (width + insets.left - insets.right) / 2;
          for (final name in ['login', 'register', 'forgot']) {
            final reg = RegistrationFixture();
            final recovery = RecoveryFixture();
            final Widget page = switch (name) {
              'login' => LoginScreen(authController: auth.auth),
              'register' => RegisterScreen(controller: reg.controller),
              _ => ForgotPasswordScreen(controller: recovery.controller)
            };
            await tester.pumpWidget(MaterialApp(
                theme: recoveryTheme(),
                home: MediaQuery(
                    data: MediaQueryData(
                        size: Size(width, 950),
                        padding: insets,
                        viewPadding: insets,
                        viewInsets: EdgeInsets.only(bottom: keyboard),
                        textScaler: TextScaler.linear(scale)),
                    child: page)));
            await tester.pumpAndSettle();
            final heading = find.byType(AuthHeading);
            for (final text in find
                .descendant(of: heading, matching: find.byType(Text))
                .evaluate()) {
              final widget = text.widget as Text;
              expect(widget.textAlign, TextAlign.center);
              expect((tester.getCenter(find.byWidget(widget)).dx - axis).abs(),
                  lessThan(.5),
                  reason: name);
            }
            final brand = name == 'forgot'
                ? find.byType(AuthVerificationIcon)
                : find.byType(CirviaWordmark);
            expect((tester.getCenter(brand).dx - axis).abs(), lessThan(.5),
                reason: name);
            if (name == 'login') {
              final tagline = find.text('Kết nối và chia sẻ cùng cộng đồng');
              expect((tester.getCenter(tagline).dx - axis).abs(), lessThan(.5));
              expect(
                  tester.getRect(find.text('Ghi nhớ đăng nhập')).right,
                  lessThanOrEqualTo(
                      tester.getRect(find.text('Quên mật khẩu?')).left));
            }
            final label = tester.widget<Text>(find.text('Email'));
            expect(label.textAlign, isNot(TextAlign.center));
            final input = find.byType(TextFormField).first;
            final inputRect = tester.getRect(input);
            expect(inputRect.width, lessThanOrEqualTo(440));
            final button = find.widgetWithText(
                ElevatedButton,
                switch (name) {
                  'login' => 'Đăng nhập',
                  'register' => 'Đăng ký',
                  _ => 'Gửi mã xác thực'
                });
            await tester.ensureVisible(button);
            await tester.pumpAndSettle();
            final buttonRect = tester.getRect(button);
            expect((buttonRect.left - inputRect.left).abs(), lessThan(.5));
            expect((buttonRect.right - inputRect.right).abs(), lessThan(.5));
            expect(tester.takeException(), isNull, reason: name);
            await tester.pumpWidget(const SizedBox.shrink());
            if (name != 'register') reg.controller.dispose();
            if (name != 'forgot') recovery.controller.dispose();
          }
        });
      }
    }
  }
}
