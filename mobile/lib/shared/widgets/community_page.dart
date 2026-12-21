import 'package:flutter/material.dart';
import '../theme/community_theme.dart';

/// Presentation scope for the people lists; does not replace the app theme.
class CommunityPage extends StatelessWidget {
  final WidgetBuilder builder;
  const CommunityPage({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    final parent = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    return Theme(
      data: CommunityTheme.scoped(parent).copyWith(
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: CommunityTheme.of(context).primaryColor,
          selectionColor: CommunityTheme.of(context).primarySoft,
          selectionHandleColor: CommunityTheme.of(context).primaryColor,
        ),
        textTheme: parent.textTheme.apply(
          bodyColor: CommunityTheme.of(context).textPrimaryColor,
          displayColor: CommunityTheme.of(context).textPrimaryColor,
        ),
        appBarTheme: parent.appBarTheme.copyWith(
          backgroundColor: CommunityTheme.of(context).backgroundColor,
          foregroundColor: CommunityTheme.of(context).textPrimaryColor,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          titleSpacing: 16,
          toolbarHeight: 56 * (scale < 1 ? 1 : scale),
          titleTextStyle: TextStyle(
            fontSize: 20,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: CommunityTheme.of(context).textPrimaryColor,
          ),
        ),
        cardTheme: CardThemeData(
          color: CommunityTheme.of(context).surfaceColor,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: CommunityTheme.of(context).borderSoftColor),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
          backgroundColor: CommunityTheme.brandBlue,
          foregroundColor: CommunityTheme.onBrand,
          minimumSize: const Size(0, 48),
          shape: shape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        )),
        outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
          backgroundColor: CommunityTheme.of(context).surfaceColor,
          foregroundColor: CommunityTheme.of(context).textSecondaryColor,
          side: BorderSide(color: CommunityTheme.of(context).borderColor),
          minimumSize: const Size(0, 48),
          shape: shape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        )),
      ),
      child: Builder(builder: builder),
    );
  }
}
