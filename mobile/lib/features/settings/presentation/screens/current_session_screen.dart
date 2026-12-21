import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../shared/theme/community_theme.dart';
import '../widgets/settings_page.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';

class CurrentSessionScreen extends StatefulWidget {
  final AuthController authController;
  const CurrentSessionScreen({super.key, required this.authController});

  @override
  State<CurrentSessionScreen> createState() => _CurrentSessionScreenState();
}

class _CurrentSessionScreenState extends State<CurrentSessionScreen> {
  bool _checking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      await widget.authController.refreshCurrentUser();
    } catch (error) {
      if (mounted) {
        _error = error is ApiException
            ? error.message
            : 'Không thể kiểm tra phiên. Vui lòng thử lại.';
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.authController,
        builder: (context, _) {
          final verified = widget.authController.lastVerifiedAt;
          return SettingsPage(
              builder: (context) => Scaffold(
                    appBar: AppBar(title: const Text('Phiên đăng nhập')),
                    body: SafeArea(
                        child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                          Card(
                              child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(Icons.phone_android_outlined,
                                            size: 32,
                                            color: CommunityTheme.of(context)
                                                .primaryColor),
                                        const SizedBox(height: 16),
                                        Text('Thiết bị này',
                                            style: TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    CommunityTheme.of(context)
                                                        .textPrimaryColor)),
                                        const SizedBox(height: 8),
                                        Text(
                                            widget.authController
                                                    .isAuthenticated
                                                ? 'Đã đăng nhập'
                                                : 'Phiên đăng nhập đã kết thúc',
                                            style: const TextStyle(
                                                fontSize: 14, height: 1.5)),
                                        if (verified != null) ...[
                                          const SizedBox(height: 12),
                                          Text(
                                              'Lần kiểm tra thành công gần nhất: '
                                              '${DateFormat('HH:mm · dd/MM/yyyy').format(verified.toLocal())}',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  height: 1.5,
                                                  color:
                                                      CommunityTheme.of(context)
                                                          .textSecondaryColor)),
                                        ],
                                      ]))),
                          const SizedBox(height: 20),
                          Text(
                              'Bạn đang xem phiên trên thiết bị này. Đăng xuất sẽ kết thúc '
                              'phiên cục bộ và gửi yêu cầu thu hồi phiên hiện tại tới máy chủ.',
                              style: TextStyle(
                                  fontSize: 14,
                                  height: 1.6,
                                  color: CommunityTheme.of(context)
                                      .textSecondaryColor)),
                          const SizedBox(height: 12),
                          Text(
                              'Cirvia chưa hỗ trợ xem hoặc đăng xuất các thiết bị khác trong ứng dụng.',
                              style: TextStyle(
                                  fontSize: 14,
                                  height: 1.6,
                                  color: CommunityTheme.of(context)
                                      .textSecondaryColor)),
                          const SizedBox(height: 24),
                          OutlinedButton.icon(
                              onPressed: () => Navigator.of(context)
                                  .pushNamed('/account-information'),
                              icon: const Icon(Icons.person_outline),
                              label: const Text('Thông tin tài khoản')),
                          const SizedBox(height: 12),
                          if (_error != null) ...[
                            Text(_error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: CommunityTheme.of(context)
                                        .destructiveColor,
                                    height: 1.5)),
                            const SizedBox(height: 12),
                          ],
                          OutlinedButton.icon(
                              onPressed: _checking ? null : _check,
                              icon: _checking
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : const Icon(Icons.refresh),
                              label: Text(_checking
                                  ? 'Đang kiểm tra…'
                                  : 'Kiểm tra phiên')),
                        ])),
                  ));
        },
      );
}
