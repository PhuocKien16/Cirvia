import 'package:flutter/material.dart';
import '../theme/cirvia_icons.dart';
import '../theme/community_theme.dart';

class CommunitySearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  const CommunitySearchField(
      {super.key,
      required this.controller,
      required this.hintText,
      required this.onChanged,
      required this.onClear});

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final colors = CommunityTheme.of(context);
          return TextField(
            controller: controller,
            cursorColor: colors.primaryColor,
            maxLength: 50,
            textInputAction: TextInputAction.search,
            onChanged: onChanged,
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
            style: TextStyle(fontSize: 14.5, color: colors.textPrimaryColor),
            decoration: InputDecoration(
              hintText: hintText,
              counterText: '',
              filled: true,
              fillColor: colors.elevatedSurfaceColor,
              hintStyle: TextStyle(color: colors.textMutedColor, fontSize: 14),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              prefixIcon: Icon(CirviaIcons.search,
                  size: 20, color: colors.textSecondaryColor),
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Xóa tìm kiếm',
                      icon: const Icon(CirviaIcons.close, size: 18),
                      color: colors.textSecondaryColor,
                      onPressed: onClear),
              border: _border(Colors.transparent),
              enabledBorder: _border(Colors.transparent),
              focusedBorder: _border(colors.primaryColor, 1.5),
            ),
          );
        },
      );

  OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(color: color, width: width));
}
