import 'package:flutter/material.dart';
import 'app/app.dart';
import 'app/di/service_locator.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ServiceLocator().initialize();
  runApp(const CirviaApp());
}
