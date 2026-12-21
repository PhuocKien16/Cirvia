import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_text_field.dart';

class AuthPasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? Function(String?)? validator;
  final bool enabled;
  final bool newPassword;
  final TextInputAction textInputAction;
  const AuthPasswordField(
      {super.key,
      required this.controller,
      required this.label,
      this.hint,
      this.validator,
      this.enabled = true,
      this.newPassword = false,
      this.textInputAction = TextInputAction.done});
  @override
  State<AuthPasswordField> createState() => _AuthPasswordFieldState();
}

class _AuthPasswordFieldState extends State<AuthPasswordField> {
  bool _hidden = true;
  @override
  Widget build(BuildContext context) => AppTextField(
      controller: widget.controller,
      label: widget.label,
      hint: widget.hint,
      enabled: widget.enabled,
      validator: widget.validator,
      obscureText: _hidden,
      enableSuggestions: false,
      autocorrect: false,
      textInputAction: widget.textInputAction,
      autofillHints: [
        widget.newPassword ? AutofillHints.newPassword : AutofillHints.password
      ],
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
          tooltip: '${_hidden ? 'Hiện' : 'Ẩn'} ${widget.label.toLowerCase()}',
          onPressed:
              widget.enabled ? () => setState(() => _hidden = !_hidden) : null,
          icon: Icon(_hidden
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined)));
}

class AuthValidators {
  static String? newPassword(String? value, {String? currentPassword}) {
    final base = password(value);
    if (base != null) return base;
    if (utf8.encode(value!).length > 72) return 'Mật khẩu tối đa 72 byte UTF-8';
    if (currentPassword != null && value == currentPassword) {
      return 'Mật khẩu mới phải khác mật khẩu hiện tại';
    }
    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Vui lòng nhập email';
    if (email.length > 255 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Email không hợp lệ';
    }
    return null;
  }

  static String? name(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Vui lòng nhập tên hiển thị';
    if (name.length < 2 || name.length > 50) {
      return 'Tên hiển thị từ 2 đến 50 ký tự';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Vui lòng nhập mật khẩu';
    if (value.length < 8 || value.length > 128) {
      return 'Mật khẩu phải từ 8 đến 128 ký tự';
    }
    return null;
  }
}
