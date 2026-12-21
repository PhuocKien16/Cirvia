import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../widgets/settings_page.dart';

class AboutCirviaScreen extends StatelessWidget {
  const AboutCirviaScreen({super.key});
  // Flutter supplies these values from pubspec metadata during a build.
  static const version = String.fromEnvironment('FLUTTER_BUILD_NAME');
  static const buildNumber = String.fromEnvironment('FLUTTER_BUILD_NUMBER');
  static String get versionLabel => version.isEmpty
      ? 'Chưa có thông tin phiên bản'
      : 'Phiên bản $version${buildNumber.isEmpty ? '' : ' (build $buildNumber)'}';

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
        builder: (context) => Scaffold(
              appBar: AppBar(title: const Text('Giới thiệu Cirvia')),
              body: SafeArea(
                  child: ListView(padding: const EdgeInsets.all(24), children: [
                const SizedBox(height: 24),
                Center(
                    child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                            color: CommunityTheme.of(context).primaryTint,
                            borderRadius: BorderRadius.circular(20)),
                        alignment: Alignment.center,
                        child: Image.asset('assets/branding/cirvia_logo.png',
                            width: 56, height: 56, fit: BoxFit.contain))),
                const SizedBox(height: 20),
                Text('Cirvia',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: CommunityTheme.of(context).textPrimaryColor)),
                const SizedBox(height: 8),
                Text(versionLabel,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 13,
                        color: CommunityTheme.of(context).textSecondaryColor)),
                const SizedBox(height: 28),
                Text(
                    'Không gian kết nối cộng đồng sinh viên, chia sẻ bài viết và '
                    'giữ liên lạc với bạn bè.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 15,
                        height: 1.6,
                        color: CommunityTheme.of(context).textPrimaryColor)),
                const SizedBox(height: 28),
                OutlinedButton.icon(
                    onPressed: () => showLicensePage(
                        context: context,
                        applicationName: 'Cirvia',
                        applicationVersion:
                            version.isEmpty ? null : versionLabel),
                    icon: const Icon(Icons.description_outlined),
                    label: const Text('Giấy phép phần mềm')),
              ])),
            ));
  }
}
