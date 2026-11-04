import 'package:flutter/material.dart';
import '../shared/theme/app_theme.dart';
import 'router/app_router.dart';

class CirviaApp extends StatelessWidget {
  const CirviaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cirvia',
      theme: AppTheme.lightTheme,
      initialRoute: '/login',
      onGenerateRoute: AppRouter.onGenerateRoute,
      debugShowCheckedModeBanner: false,
    );
  }
}
