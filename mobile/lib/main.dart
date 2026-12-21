import 'package:flutter/material.dart';
import 'app/app.dart';
import 'app/di/service_locator.dart';
import 'shared/theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appearance = await ThemeController.restore(LocalThemePreferenceStore());
  ServiceLocator().initialize();
  runApp(CirviaApp(themeController: appearance));
}
