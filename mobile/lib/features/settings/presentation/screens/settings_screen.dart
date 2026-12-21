import 'package:flutter/material.dart';
import '../../../push/presentation/push_controller.dart';
import '../../../push/presentation/push_settings_tile.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/theme/theme_controller.dart';
import '../widgets/appearance_settings.dart';
import '../widgets/settings_page.dart';
import 'about_cirvia_screen.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../widgets/account_identity.dart';
import '../widgets/settings_section.dart';

class SettingsScreen extends StatelessWidget {
  final AuthController authController;
  final PushController? pushController;
  const SettingsScreen(
      {super.key, required this.authController, this.pushController});

  Future<void> _editProfile(BuildContext context) async {
    await Navigator.of(context).pushNamed('/edit-profile');
    if (!context.mounted || !authController.isAuthenticated) return;
    try {
      await authController.refreshCurrentUser();
    } catch (_) {
      if (context.mounted && authController.isAuthenticated) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Chưa thể cập nhật thông tin tài khoản. Vui lòng thử lại.')));
      }
    }
  }

  Future<void> _logout(BuildContext context) async {
    if (authController.isLoggingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Đăng xuất khỏi Cirvia?'),
        content: const Text('Bạn có thể đăng nhập lại bất cứ lúc nào.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Hủy')),
          FilledButton(
              key: const ValueKey('logout-confirm'),
              style: FilledButton.styleFrom(
                  backgroundColor: CommunityTheme.dangerFill),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Đăng xuất')),
        ],
      ),
    );
    if (confirmed == true) await authController.logout();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: authController,
        builder: (context, _) {
          final user = authController.currentUser;
          return SettingsPage(
              builder: (context) => Scaffold(
                    appBar: AppBar(title: const Text('Cài đặt')),
                    body: SafeArea(
                        top: false,
                        child: ListView(
                          key: const ValueKey('settings-list'),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [
                            if (user != null) ...[
                              Card(
                                  child: InkWell(
                                      key: const ValueKey(
                                          'settings-user-summary'),
                                      onTap: authController.isLoggingOut
                                          ? null
                                          : () => _editProfile(context),
                                      child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Row(children: [
                                            Expanded(
                                                child: AccountIdentity(
                                                    user: user,
                                                    subtitle:
                                                        'Quản lý tài khoản của bạn')),
                                            const SizedBox(width: 8),
                                            Icon(Icons.chevron_right,
                                                size: 22,
                                                color:
                                                    CommunityTheme.of(context)
                                                        .textMutedColor),
                                          ])))),
                              const SizedBox(height: 20),
                            ],
                            SettingsSection(title: 'TÀI KHOẢN', children: [
                              SettingsTile(
                                  icon: CirviaIcons.profile,
                                  title: 'Thông tin cá nhân',
                                  subtitle: 'Chỉnh sửa thông tin hồ sơ',
                                  onTap: () => _editProfile(context)),
                              SettingsTile(
                                  icon: CirviaIcons.lock,
                                  title: 'Đổi mật khẩu',
                                  subtitle: 'Cập nhật mật khẩu đăng nhập',
                                  onTap: () => Navigator.of(context)
                                      .pushNamed('/change-password')),
                              SettingsTile(
                                  icon: CirviaIcons.security,
                                  title: 'Bảo mật tài khoản',
                                  subtitle: 'Bảo vệ tài khoản của bạn',
                                  onTap: () => Navigator.of(context)
                                      .pushNamed('/current-session')),
                            ]),
                            SettingsSection(title: 'QUYỀN RIÊNG TƯ', children: [
                              SettingsTile(
                                  icon: CirviaIcons.friends,
                                  title: 'Danh sách bạn bè',
                                  subtitle: 'Quản lý kết nối',
                                  onTap: () => Navigator.of(context)
                                      .pushNamed('/friends')),
                              SettingsTile(
                                  icon: Icons.person_off_outlined,
                                  title: 'Tài khoản đã chặn',
                                  subtitle: 'Xem và bỏ chặn người dùng',
                                  onTap: () => Navigator.of(context)
                                      .pushNamed('/blocked-users')),
                            ]),
                            SettingsSection(title: 'ỨNG DỤNG', children: [
                              if (pushController != null)
                                PushSettingsTile(controller: pushController!),
                              SettingsTile(
                                  icon: Icons.policy_outlined,
                                  title: 'Nội dung & khiếu nại',
                                  subtitle: 'Xem quyết định và gửi khiếu nại',
                                  onTap: () => Navigator.of(context)
                                      .pushNamed('/content-decisions')),
                              if (ThemeModeScope.maybeOf(context)
                                  case final appearance?)
                                AppearanceSettings(controller: appearance),
                              SettingsTile(
                                  icon: Icons.info_outline,
                                  title: 'Giới thiệu Cirvia',
                                  subtitle: 'Phiên bản và thông tin ứng dụng',
                                  onTap: () => Navigator.of(context)
                                      .pushNamed('/about-cirvia')),
                            ]),
                            Card(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                        color: CommunityTheme.of(context)
                                            .errorBorderColor)),
                                child: SettingsTile(
                                    icon: Icons.logout,
                                    title: authController.isLoggingOut
                                        ? 'Đang đăng xuất…'
                                        : 'Đăng xuất',
                                    destructive: true,
                                    onTap: authController.isLoggingOut
                                        ? null
                                        : () => _logout(context))),
                            const SizedBox(height: 20),
                            Text('Cirvia • ${AboutCirviaScreen.versionLabel}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 12,
                                    height: 1.5,
                                    color: CommunityTheme.of(context)
                                        .textSecondaryColor)),
                          ],
                        )),
                  ));
        },
      );
}
