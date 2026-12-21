import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/cirvia_wordmark.dart';
import 'auth_scope.dart';

class AuthLayout extends StatelessWidget {
  final String? appBarTitle;
  final List<Widget> children;
  final bool useAuthTheme;
  final double formMaxWidth;
  const AuthLayout(
      {super.key,
      this.appBarTitle,
      required this.children,
      this.useAuthTheme = false,
      this.formMaxWidth = 460});

  @override
  Widget build(BuildContext context) =>
      useAuthTheme ? AuthScope(builder: _content) : _content(context);

  Widget _content(BuildContext context) => Scaffold(
      appBar: appBarTitle == null ? null : AppBar(title: Text(appBarTitle!)),
      body: SafeArea(
          child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: formMaxWidth),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children))))));
}

class AuthHeading extends StatelessWidget {
  final String title;
  final String description;
  final bool centered;
  final double descriptionFontSize;
  const AuthHeading(
      {super.key,
      required this.title,
      required this.description,
      this.centered = false,
      this.descriptionFontSize = 14});
  @override
  Widget build(BuildContext context) {
    final content = Column(
        crossAxisAlignment:
            centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(title,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontSize: 24,
                  letterSpacing: -0.4,
                  fontWeight: FontWeight.w800,
                  color: CommunityTheme.of(context).textPrimaryColor)),
          const SizedBox(height: 8),
          Text(description,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                  fontSize: descriptionFontSize,
                  height: 1.5,
                  color: CommunityTheme.of(context).textSecondaryColor)),
          const SizedBox(height: 24),
        ]);
    return centered
        ? SizedBox(width: double.infinity, child: content)
        : content;
  }
}

class AuthMessage extends StatelessWidget {
  final String message;
  const AuthMessage(this.message, {super.key});
  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Semantics(
            liveRegion: true,
            child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                    color: colors.errorBackgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.errorBorderColor)),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(Icons.error_outline_rounded,
                              size: 18, color: colors.destructiveColor)),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(message,
                              style: TextStyle(
                                  fontSize: 13.5,
                                  color: colors.destructiveColor,
                                  height: 1.45))),
                    ]))));
  }
}

class AuthBrandHeader extends StatelessWidget {
  final String? subtitle;
  const AuthBrandHeader({super.key, this.subtitle});
  @override
  Widget build(BuildContext context) => Column(children: [
        const SizedBox(height: 16),
        const Center(
            child: SizedBox(
                height: 54,
                child:
                    FittedBox(fit: BoxFit.contain, child: CirviaWordmark()))),
        if (subtitle != null) ...[
          const SizedBox(height: 12),
          Text(subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: CommunityTheme.of(context).textSecondaryColor)),
        ],
        const SizedBox(height: 24),
      ]);
}

class AuthVerificationIcon extends StatelessWidget {
  final IconData icon;
  const AuthVerificationIcon(
      {super.key, this.icon = Icons.mark_email_read_outlined});
  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    return Center(
        child: Container(
      width: 76,
      height: 76,
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
          color: colors.primaryTint,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.primarySoft)),
      child: Icon(icon, size: 36, color: colors.primaryColor),
    ));
  }
}
