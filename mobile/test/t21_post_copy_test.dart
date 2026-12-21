import 'package:cirvia_mobile/features/posts/presentation/widgets/post_card_widget.dart';
import 'package:cirvia_mobile/shared/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'post_card_layout_test.dart' show cardPost;

void main() {
  for (final fails in [false, true]) {
    testWidgets(
        'copy menu ${fails ? 'reports clipboard failure' : 'copies exact Vietnamese content'}',
        (tester) async {
      final writes = <String>[];
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          if (fails) throw PlatformException(code: 'clipboard-unavailable');
          writes.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      const content = 'Tiếng Việt có dấu: chia sẻ, kết nối.\nDòng thứ hai.';
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
            body: SingleChildScrollView(
                child: PostCardWidget(
          post: cardPost(text: content),
          onLikeTap: () {},
          onCommentTap: () {},
          onPostTap: () {},
        ))),
      ));
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sao chép nội dung'));
      await tester.pumpAndSettle();
      expect(writes, fails ? isEmpty : [content]);
      expect(
          find.text(fails
              ? 'Không thể sao chép. Vui lòng thử lại.'
              : 'Đã sao chép nội dung bài viết'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
