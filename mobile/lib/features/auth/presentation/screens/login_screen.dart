import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../widgets/auth_scope.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_password_field.dart';

class LoginScreen extends StatefulWidget {
  final AuthController authController;
  final bool registrationVerified;
  const LoginScreen(
      {super.key,
      required this.authController,
      this.registrationVerified = false});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _rememberMe = false;
  bool _noticeScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.authController.addListener(_sessionChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.registrationVerified) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Xác thực email thành công. Bạn có thể đăng nhập.')));
      }
      _tryRestoreSession();
      _sessionChanged();
    });
  }

  void _sessionChanged() {
    final auth = widget.authController;
    if (_noticeScheduled ||
        auth.isRestoring ||
        auth.isLoggingOut ||
        auth.sessionNotice == null) {
      return;
    }
    _noticeScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _noticeScheduled = false;
      if (!mounted) return;
      final notice = auth.takeSessionNotice();
      if (notice != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(notice)));
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _tryRestoreSession() async {
    final restored = await widget.authController.restoreSession();
    if (restored && mounted) {
      Navigator.of(context).pushReplacementNamed('/feed');
    }
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final success = await widget.authController.login(
        _emailController.text, _passwordController.text,
        rememberMe: _rememberMe);
    if (success && mounted) Navigator.of(context).pushReplacementNamed('/feed');
  }

  @override
  void dispose() {
    widget.authController.removeListener(_sessionChanged);
    _emailController.dispose();
    _passwordController.clear();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AuthScope(
      builder: (context) => ListenableBuilder(
          listenable: widget.authController,
          builder: (context, _) {
            final auth = widget.authController;
            if (auth.isRestoring || auth.isClearingSession) {
              return Scaffold(
                  body: SafeArea(
                      child: Center(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(auth.isLoggingOut
                    ? 'Đang kết thúc phiên đăng nhập…'
                    : 'Đang kiểm tra phiên đăng nhập…')
              ]))));
            }
            final canEdit = !auth.isLoading && !auth.sessionCleanupFailed;
            final enabled = canEdit && !auth.isLoggingOut;
            return AuthLayout(formMaxWidth: 440, children: [
              const AuthBrandHeader(
                  subtitle: 'Kết nối và chia sẻ cùng cộng đồng'),
              const AuthHeading(
                  centered: true,
                  descriptionFontSize: 13,
                  title: 'Chào mừng trở lại!',
                  description: 'Đăng nhập để tiếp tục hành trình của bạn.'),
              AutofillGroup(
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Form(
                      key: _formKey,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (auth.isLoggingOut) ...[
                              const LinearProgressIndicator(),
                              const SizedBox(height: 12),
                              Text('Đang xác nhận đăng xuất với máy chủ…',
                                  style: TextStyle(
                                      color: CommunityTheme.of(context)
                                          .textSecondaryColor)),
                              const SizedBox(height: 16),
                            ],
                            if (auth.sessionCleanupFailed) ...[
                              const AuthMessage(
                                  'Chưa thể xóa phiên đã lưu. Vui lòng thử lại đăng xuất.'),
                              TextButton(
                                  onPressed: auth.retrySessionCleanup,
                                  child: const Text('Thử lại đăng xuất')),
                            ],
                            if (auth.restoreError != null) ...[
                              AuthMessage(auth.restoreError!,
                                  key: const ValueKey('restore-error')),
                              TextButton.icon(
                                  onPressed: _tryRestoreSession,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Thử lại kết nối')),
                            ],
                            if (auth.errorMessage != null)
                              AuthMessage(auth.errorMessage!),
                            AppTextField(
                                key: const ValueKey('login-email'),
                                controller: _emailController,
                                label: 'Email',
                                hint: 'Nhập email của bạn',
                                enabled: canEdit,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                enableSuggestions: false,
                                validator: AuthValidators.email,
                                prefixIcon: const Icon(Icons.mail_outline),
                                autofillHints: const [AutofillHints.username],
                                textInputAction: TextInputAction.next),
                            const SizedBox(height: 16),
                            AuthPasswordField(
                                key: const ValueKey('login-password'),
                                controller: _passwordController,
                                label: 'Mật khẩu',
                                hint: 'Nhập mật khẩu',
                                enabled: canEdit,
                                validator: (value) =>
                                    value == null || value.isEmpty
                                        ? 'Vui lòng nhập mật khẩu'
                                        : null),
                            const SizedBox(height: 12),
                            Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                      flex: 3,
                                      child: Row(children: [
                                        Checkbox(
                                            value: _rememberMe,
                                            visualDensity:
                                                VisualDensity.compact,
                                            semanticLabel: 'Ghi nhớ đăng nhập',
                                            onChanged: enabled
                                                ? (value) => setState(() =>
                                                    _rememberMe =
                                                        value ?? false)
                                                : null),
                                        const Flexible(
                                            child: Text('Ghi nhớ đăng nhập',
                                                style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight:
                                                        FontWeight.w500))),
                                      ])),
                                  Flexible(
                                      flex: 2,
                                      child: Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                              style: TextButton.styleFrom(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                          horizontal: 4,
                                                          vertical: 8),
                                                  minimumSize:
                                                      const Size(0, 40)),
                                              onPressed: enabled
                                                  ? () => Navigator.of(context)
                                                      .pushNamed(
                                                          '/forgot-password')
                                                  : null,
                                              child: const Text(
                                                  'Quên mật khẩu?',
                                                  textAlign: TextAlign.end,
                                                  style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600))))),
                                ]),
                            const SizedBox(height: 4),
                            Text(
                                'Chỉ lưu phiên an toàn trên thiết bị khi được chọn. Không lưu mật khẩu.',
                                style: TextStyle(
                                    fontSize: 12,
                                    height: 1.45,
                                    color: CommunityTheme.of(context)
                                        .textSecondaryColor)),
                            const SizedBox(height: 24),
                            AppButton(
                                key: const ValueKey('login-submit'),
                                label: 'Đăng nhập',
                                isLoading: auth.isLoading,
                                onPressed: enabled ? _handleLogin : null),
                          ]))),
              const SizedBox(height: 16),
              Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Chưa có tài khoản?',
                        style: TextStyle(
                            fontSize: 14,
                            color:
                                CommunityTheme.of(context).textSecondaryColor)),
                    TextButton(
                        onPressed: enabled
                            ? () => Navigator.of(context).pushNamed('/register')
                            : null,
                        child: const Text('Đăng ký',
                            style: TextStyle(fontWeight: FontWeight.w600))),
                  ]),
            ]);
          }));
}
