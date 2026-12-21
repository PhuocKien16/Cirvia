import 'dart:io';
import 'dart:ui' as ui;

import 'package:cirvia_mobile/features/reports/domain/models/report_reason.dart';
import 'package:cirvia_mobile/features/reports/domain/models/report_target_type.dart';
import 'package:cirvia_mobile/features/reports/presentation/widgets/report_modal_bottom_sheet.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:cirvia_mobile/shared/theme/community_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/community_test_font.dart';

void main() {
  setUpAll(loadCommunityTestFont);
  final boundary = GlobalKey();

  Future<void> openReport(WidgetTester tester, double width, double scale,
      {double keyboard = 0}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final theme = AppTheme.lightTheme;
    await tester.pumpWidget(RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'D3Roboto')),
          builder: (_, child) => MediaQuery(
            data: MediaQueryData(
              size: Size(width, 800),
              textScaler: TextScaler.linear(scale),
              viewInsets: EdgeInsets.only(bottom: keyboard),
              padding: const EdgeInsets.only(bottom: 24),
            ),
            child: child!,
          ),
          home: Scaffold(body: Builder(builder: (context) {
            return TextButton(
              onPressed: () => ReportModalBottomSheet.show(context,
                  targetType: ReportTargetType.comment,
                  targetId: 1,
                  targetAuthorName:
                      'Nguyễn Phước Kiên tên hiển thị rất dài ' * 3,
                  targetSnippet:
                      'Nội dung tiếng Việt nhiều dấu và xuống dòng.\n' * 8),
              child: const Text('Mở báo cáo'),
            );
          })),
        )));
    await tester.tap(find.text('Mở báo cáo'));
    await tester.pumpAndSettle();
  }

  testWidgets('report controls retain Electric Blue on the root modal route',
      (tester) async {
    await openReport(tester, 393, 1);
    final radio = tester
        .widget<Radio<ReportReason>>(find.byType(Radio<ReportReason>).first);
    expect(radio.activeColor, CommunityTheme.primaryColor);
    final submit = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(submit.style!.backgroundColor!.resolve({}),
        CommunityTheme.primaryColor);
    expect(
        tester
            .widget<TextField>(find.byType(TextField))
            .decoration!
            .focusedBorder!
            .borderSide
            .color,
        CommunityTheme.primaryColor);
  });

  for (final width in [360.0, 393.0, 430.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final keyboard in [0.0, 280.0]) {
        testWidgets('report fits $width dp / $scale text / keyboard $keyboard',
            (tester) async {
          await openReport(tester, width, scale, keyboard: keyboard);
          final phase = Platform.environment['T21_CAPTURE_PHASE'];
          if (phase != null &&
              width == 360 &&
              keyboard == 0 &&
              (scale == 1 || scale == 2)) {
            final render = boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final image = await render.toImage(pixelRatio: 2);
              final bytes =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              await File(
                      '../project/docs/reports/assets/t21/$phase-widget-report-360-${(scale * 100).toInt()}.png')
                  .writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          expect(tester.takeException(), isNull);
          expect(find.text('Báo cáo bình luận'), findsOneWidget);
          await tester.ensureVisible(find.byType(TextField));
          await tester.enterText(find.byType(TextField), 'Chi tiết tiếng Việt');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final submit = tester.getRect(find.byType(ElevatedButton));
          expect(submit.right, lessThanOrEqualTo(width));
          expect(submit.bottom, lessThanOrEqualTo(800 - keyboard));
          await tester.tap(find.text('Hủy'));
          await tester.pumpAndSettle();
          expect(find.byType(ReportModalBottomSheet), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
