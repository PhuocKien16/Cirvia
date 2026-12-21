import 'package:cirvia_mobile/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'profile_layout_test.dart' show ProfileHarness;
import 'support/community_test_font.dart';

void main() {
  setUpAll(loadCommunityTestFont);
  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Edit Profile uses blue controls and fits $width / $scale',
          (tester) async {
        tester.view.physicalSize = Size(width, 950);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final h = ProfileHarness();
        addTearDown(h.dispose);
        final theme = AppTheme.lightTheme;
        await tester.pumpWidget(MaterialApp(
          theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'D3Roboto')),
          builder: (_, child) => MediaQuery(
            data: MediaQueryData(
                size: Size(width, 950), textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: EditProfileScreen(
              authController: h.auth, profileController: h.profile),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final gallery = find.widgetWithText(TextButton, 'Thư viện');
        expect(Theme.of(tester.element(gallery)).colorScheme.primary,
            CommunityTheme.primaryColor);
        final inputTheme =
            Theme.of(tester.element(find.byType(TextFormField).first))
                .inputDecorationTheme;
        expect(inputTheme.focusedBorder!.borderSide.color,
            CommunityTheme.primaryColor);
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
