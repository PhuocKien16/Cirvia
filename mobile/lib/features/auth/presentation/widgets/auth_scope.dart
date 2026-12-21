import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';

/// Auth presentation only; does not replace the app or community themes.
class AuthScope extends StatelessWidget {
  final WidgetBuilder builder;
  const AuthScope({super.key, required this.builder});
  @override
  Widget build(BuildContext context) => CommunityPage(builder: (context) {
        final parent = Theme.of(context);
        final colors = CommunityTheme.of(context);
        OutlineInputBorder border(Color color, [double width = 1]) =>
            OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: color, width: width));
        return Theme(
            data: parent.copyWith(
                appBarTheme: parent.appBarTheme.copyWith(
                    titleTextStyle: parent.appBarTheme.titleTextStyle?.copyWith(
                        fontFamily: parent.textTheme.titleLarge?.fontFamily)),
                colorScheme: parent.colorScheme.copyWith(
                    onSurfaceVariant: colors.textSecondaryColor,
                    error: colors.destructiveColor),
                inputDecorationTheme: parent.inputDecorationTheme.copyWith(
                    filled: true,
                    fillColor: colors.surfaceColor,
                    enabledBorder: border(colors.inputBorderColor),
                    focusedBorder: border(colors.primaryColor, 1.75),
                    errorBorder: border(colors.destructiveColor),
                    focusedErrorBorder: border(colors.destructiveColor, 1.75),
                    prefixIconColor: colors.textSecondaryColor,
                    suffixIconColor: colors.primaryColor,
                    errorStyle:
                        TextStyle(color: colors.destructiveColor, height: 1.4),
                    errorMaxLines: 3),
                elevatedButtonTheme: ElevatedButtonThemeData(
                    style: ElevatedButton.styleFrom(
                        foregroundColor: CommunityTheme.onBrand,
                        backgroundColor: CommunityTheme.brandBlue,
                        minimumSize: const Size.fromHeight(50),
                        elevation: 0,
                        textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.1),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)))),
                textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: colors.primaryColor)),
                iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: colors.primaryColor)),
                checkboxTheme: parent.checkboxTheme.copyWith(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)), checkColor: const WidgetStatePropertyAll(CommunityTheme.onBrand), fillColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? (states.contains(WidgetState.disabled) ? colors.textMutedColor : CommunityTheme.brandBlue) : Colors.transparent)),
                cardTheme: parent.cardTheme.copyWith(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: colors.borderColor)))),
            child: Builder(builder: builder));
      });
}
