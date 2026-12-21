import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/app_button.dart';
import '../controllers/auth_controller.dart';

class ProfileScreen extends StatelessWidget {
  final AuthController authController;

  const ProfileScreen({super.key, required this.authController});

  @override
  Widget build(BuildContext context) {
    final user = authController.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Hồ sơ của tôi')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: CircleAvatar(
                  radius: 40,
                  backgroundColor: CommunityTheme.brandBlue,
                  foregroundColor: Colors.white,
                  child: Text(
                    (user?.displayName.isNotEmpty ?? false)
                        ? user!.displayName[0].toUpperCase()
                        : 'U',
                    style: const TextStyle(
                        fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  user?.displayName ?? '',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              Center(
                child: Text(
                  user?.email ?? '',
                  style: TextStyle(
                      color: CommunityTheme.of(context).textSecondaryColor,
                      fontSize: 14),
                ),
              ),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),
              _buildInfoRow(context, 'Vai trò (Role):',
                  user?.role.name.toUpperCase() ?? 'USER'),
              const SizedBox(height: 8),
              _buildInfoRow(context, 'Trạng thái:',
                  user?.status.name.toUpperCase() ?? 'ACTIVE'),
              const SizedBox(height: 8),
              _buildInfoRow(
                  context, 'Giới thiệu (Bio):', user?.bio ?? 'Chưa cập nhật'),
              const Spacer(),
              AppButton(
                label: 'Đăng xuất',
                onPressed: () async {
                  await authController.logout();
                  if (context.mounted) {
                    Navigator.of(context)
                        .pushNamedAndRemoveUntil('/login', (route) => false);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                color: CommunityTheme.of(context).textSecondaryColor,
                fontSize: 14)),
        Text(value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      ],
    );
  }
}
