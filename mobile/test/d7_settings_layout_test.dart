import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/auth/data/repositories/password_api_repository.dart';
import 'package:cirvia_mobile/features/auth/presentation/controllers/change_password_controller.dart';
import 'package:cirvia_mobile/features/auth/presentation/screens/change_password_screen.dart';
import 'package:cirvia_mobile/features/blocking/domain/models/blocked_user_model.dart';
import 'package:cirvia_mobile/features/blocking/presentation/controllers/blocking_controller.dart';
import 'package:cirvia_mobile/features/blocking/presentation/screens/blocked_users_screen.dart';
import 'package:cirvia_mobile/features/friend_requests/presentation/controllers/friend_request_controller.dart';
import 'package:cirvia_mobile/features/posts/domain/models/paginated_result.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'support/auth_session_fixture.dart';
import 'friend_request_test.dart' show RequestsFixture;
import 'user_blocking_test.dart' show BlockingFixture;
import 'password_recovery_test.dart' show loadRecoveryTestFont;

void main() {
  setUpAll(loadRecoveryTestFont);
  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'D7 password keyboard and blocked long name fit $width at $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 950);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final harness = AuthTestHarness();
        addTearDown(harness.dispose);
        await harness.loginA();
        final repo = BlockingFixture()
          ..list = (_) async => PaginatedResult(items: [
                BlockedUserModel(
                    userId: 2,
                    displayName:
                        'Nguyễn Hoàng Phương Anh với tên hiển thị rất dài',
                    blockedAt: DateTime.utc(2026, 11, 16))
              ], totalElements: 1, totalPages: 1, currentPage: 0);
        final requests = FriendRequestController(RequestsFixture());
        final blocked = BlockingController(repo, requests);
        addTearDown(() {
          blocked.dispose();
          requests.dispose();
        });
        for (final keyboard in [true, false]) {
          final page = keyboard
              ? ChangePasswordScreen(
                  controller: ChangePasswordController(
                      PasswordApiRepository(harness.api), harness.auth))
              : BlockedUsersScreen(controller: blocked);
          await tester.pumpWidget(MaterialApp(
              theme: AppTheme.lightTheme,
              home: MediaQuery(
                  data: MediaQueryData(
                      textScaler: TextScaler.linear(scale),
                      viewInsets: EdgeInsets.only(bottom: keyboard ? 280 : 0)),
                  child: page)));
          await tester.pumpAndSettle();
          final target = find.text(keyboard ? 'Cập nhật mật khẩu' : 'Bỏ chặn');
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          expect(tester.getRect(target).right, lessThanOrEqualTo(width));
          expect(tester.takeException(), isNull);
          if (!keyboard) {
            await tester.tap(target);
            await tester.pumpAndSettle();
            expect(find.byType(AlertDialog), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }
  }
}
