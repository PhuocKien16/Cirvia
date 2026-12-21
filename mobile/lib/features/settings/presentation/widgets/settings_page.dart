import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';

/// D7 layout scope, inheriting the app's selected brightness.
class SettingsPage extends StatelessWidget {
  static const destructive = CommunityTheme.destructiveColor;
  static const destructiveBorder = CommunityTheme.errorBorderColor;
  static const rowDivider = CommunityTheme.receivedMessageColor;
  final WidgetBuilder builder;
  const SettingsPage({super.key, required this.builder});

  @override
  Widget build(BuildContext context) => CommunityPage(builder: (context) {
        final parent = Theme.of(context);
        final destructive = CommunityTheme.of(context).destructiveColor;
        final rowDivider = CommunityTheme.of(context).borderSoftColor;
        OutlineInputBorder border(Color color, [double width = 1]) =>
            OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: color, width: width));
        return Theme(
            data: parent.copyWith(
                colorScheme: parent.colorScheme.copyWith(error: destructive),
                dividerTheme:
                    DividerThemeData(color: rowDivider, space: 1, thickness: 1),
                cardTheme: parent.cardTheme.copyWith(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                            color: CommunityTheme.of(context).dark
                                ? CommunityTheme.of(context).borderColor
                                : CommunityTheme.of(context).borderSoftColor))),
                dialogTheme: parent.dialogTheme.copyWith(
                    backgroundColor: CommunityTheme.of(context).surfaceColor,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20))),
                textButtonTheme: TextButtonThemeData(
                    style: TextButton.styleFrom(
                        foregroundColor:
                            CommunityTheme.of(context).primaryColor)),
                elevatedButtonTheme: ElevatedButtonThemeData(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: CommunityTheme.brandBlue,
                        foregroundColor: CommunityTheme.onBrand,
                        minimumSize: const Size.fromHeight(48),
                        elevation: 0,
                        shape:
                            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
                iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: CommunityTheme.of(context).primaryColor)),
                inputDecorationTheme: parent.inputDecorationTheme.copyWith(enabledBorder: border(CommunityTheme.of(context).borderColor), focusedBorder: border(CommunityTheme.of(context).primaryColor, 1.5), errorBorder: border(destructive), focusedErrorBorder: border(destructive, 1.5), prefixIconColor: CommunityTheme.of(context).textSecondaryColor, suffixIconColor: CommunityTheme.of(context).primaryColor, errorStyle: TextStyle(color: destructive, height: 1.4))),
            child: Builder(builder: builder));
      });
}
