import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../shared/theme/community_theme.dart';
import '../widgets/settings_page.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/domain/models/user_model.dart';
import '../widgets/account_identity.dart';

class AccountInformationScreen extends StatefulWidget {
  final AuthController authController;
  const AccountInformationScreen({super.key, required this.authController});

  @override
  State<AccountInformationScreen> createState() =>
      _AccountInformationScreenState();
}

class _AccountInformationScreenState extends State<AccountInformationScreen> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.authController.refreshCurrentUser();
    } catch (error) {
      if (mounted) {
        _error = error is ApiException
            ? error.message
            : 'Không thể tải thông tin tài khoản. Vui lòng thử lại.';
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    await Navigator.of(context).pushNamed('/edit-profile');
    if (mounted && widget.authController.isAuthenticated) await _load();
  }

  Widget _field(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  color: CommunityTheme.of(context).textSecondaryColor,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          SelectableText(value.isEmpty ? 'Chưa có thông tin' : value,
              style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: CommunityTheme.of(context).textPrimaryColor)),
        ]),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.authController,
        builder: (context, _) {
          final user = widget.authController.currentUser;
          return SettingsPage(
              builder: (context) => Scaffold(
                    appBar: AppBar(title: const Text('Thông tin tài khoản')),
                    body: SafeArea(
                        child: RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          children: [
                            if (_error != null) ...[
                              Text(_error!,
                                  key: const ValueKey(
                                      'account-information-error'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: CommunityTheme.of(context)
                                          .destructiveColor,
                                      height: 1.5)),
                              TextButton.icon(
                                  onPressed: _loading ? null : _load,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Thử lại')),
                              const SizedBox(height: 16),
                            ],
                            if (_loading)
                              const Padding(
                                  padding: EdgeInsets.all(40),
                                  child: Center(
                                      child: CircularProgressIndicator(
                                          semanticsLabel:
                                              'Đang tải thông tin tài khoản')))
                            else if (user == null)
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 32),
                                  child: Text(
                                      'Chưa có thông tin tài khoản. Vui lòng đăng nhập lại.',
                                      textAlign: TextAlign.center))
                            else ...[
                              Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  child: AccountIdentity(
                                      user: user,
                                      subtitle: 'Thông tin cá nhân của bạn')),
                              const SizedBox(height: 16),
                              Card(
                                  child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            _field('Tên hiển thị',
                                                user.displayName),
                                            Divider(
                                                height: 1,
                                                color:
                                                    CommunityTheme.of(context)
                                                        .dividerColor),
                                            _field('Email', user.email),
                                            Divider(
                                                height: 1,
                                                color:
                                                    CommunityTheme.of(context)
                                                        .dividerColor),
                                            _field(
                                                'Ngày tham gia',
                                                user.createdAt == null
                                                    ? ''
                                                    : DateFormat('dd/MM/yyyy')
                                                        .format(user.createdAt!
                                                            .toLocal())),
                                            if (user.status ==
                                                UserStatus.active) ...[
                                              Divider(
                                                  height: 1,
                                                  color:
                                                      CommunityTheme.of(context)
                                                          .dividerColor),
                                              _field('Trạng thái',
                                                  'Đang hoạt động'),
                                            ],
                                          ]))),
                              const SizedBox(height: 12),
                              Text(
                                  'Email chỉ hiển thị trong thông tin tài khoản của bạn.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      height: 1.5,
                                      color: CommunityTheme.of(context)
                                          .textSecondaryColor)),
                              const SizedBox(height: 24),
                              FilledButton.icon(
                                  onPressed: _edit,
                                  icon: const Icon(
                                      Icons.manage_accounts_outlined,
                                      size: 20),
                                  label: const Text('Chỉnh sửa hồ sơ')),
                            ],
                          ]),
                    )),
                  ));
        },
      );
}
