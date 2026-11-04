import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/app/app.dart';
import 'package:cirvia_mobile/app/di/service_locator.dart';

void main() {
  testWidgets('CirviaApp smoke test initializes correctly', (WidgetTester tester) async {
    ServiceLocator().initialize();
    await tester.pumpWidget(const CirviaApp());
    expect(find.byType(CirviaApp), findsOneWidget);
  });
}
