import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../theme/app_theme.dart';

class ProfileAvatar extends StatelessWidget {
  final String displayName;
  final String? avatarId;
  final File? localFile;
  final double radius;
  final Color? backgroundColor, foregroundColor;
  const ProfileAvatar(
      {super.key,
      required this.displayName,
      this.avatarId,
      this.localFile,
      this.backgroundColor,
      this.foregroundColor,
      this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final fallback = Center(
        child: Text(
      displayName.isEmpty ? '?' : displayName.characters.first.toUpperCase(),
      style: TextStyle(
          color: foregroundColor ?? AppTheme.of(context).primaryColor,
          fontWeight: FontWeight.bold,
          fontSize: radius * .8),
    ));
    final path = avatarId;
    final base = AppConfig.apiBaseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
    final url =
        path == null ? null : (path.startsWith('/') ? '$base$path' : path);
    final image = localFile != null
        ? Image.file(localFile!,
            fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback)
        : url == null || url.isEmpty
            ? fallback
            : Image.network(url,
                fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback);
    return ClipOval(
        child: Container(
      width: radius * 2,
      height: radius * 2,
      color: backgroundColor ?? AppTheme.of(context).primaryTint,
      child: image,
    ));
  }
}
