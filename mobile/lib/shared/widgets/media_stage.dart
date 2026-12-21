import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Fullscreen media keeps dark chrome and readable system controls in all modes.
class MediaStage extends StatelessWidget {
  final Widget child;
  const MediaStage({super.key, required this.child});
  @override
  Widget build(BuildContext context) => AnnotatedRegion(
      value: AppTheme.overlay(Brightness.dark),
      child: Theme(data: AppTheme.darkTheme, child: child));
}
