import 'package:flutter/material.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../controllers/registration_controller.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_password_field.dart';
import 'registration_otp_screen.dart';

class RegisterScreen extends StatefulWidget {
  final RegistrationController controller;
  const RegisterScreen({super.key, required this.controller});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _form = GlobalKey<FormState>();

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final success = await widget.controller.register(
        email: _email.text, password: _password.text, displayName: _name.text);
    if (!mounted || !success) return;
    _password.clear();
    _confirmation.clear();
    final verified = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => RegistrationOtpScreen(controller: widget.controller)));
    if (verified == true && mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false,
          arguments: 'registration-verified');
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _password.dispose();
    _confirmation.dispose();
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final enabled = !widget.controller.isBusy;
        return AuthLayout(
            useAuthTheme: true,
            appBarTitle: '',
            formMaxWidth: 440,
            children: [
              const AuthBrandHeader(),
              const AuthHeading(
                  centered: true,
                  title: 'Tạo tài khoản mới',
                  description: 'Tham gia cộng đồng Cirvia ngay hôm nay'),
              AutofillGroup(
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Form(
                      key: _form,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (widget.controller.error != null)
                              AuthMessage(widget.controller.error!),
                            AppTextField(
                                controller: _name,
                                label: 'Tên hiển thị',
                                hint: 'Nhập tên hiển thị',
                                enabled: enabled,
                                validator: AuthValidators.name,
                                prefixIcon: const Icon(Icons.person_outline),
                                autofillHints: const [AutofillHints.name],
                                textInputAction: TextInputAction.next),
                            const SizedBox(height: 16),
                            AppTextField(
                                controller: _email,
                                label: 'Email',
                                hint: 'Nhập địa chỉ email',
                                enabled: enabled,
                                validator: AuthValidators.email,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                enableSuggestions: false,
                                prefixIcon: const Icon(Icons.mail_outline),
                                autofillHints: const [AutofillHints.email],
                                textInputAction: TextInputAction.next),
                            const SizedBox(height: 16),
                            AuthPasswordField(
                                controller: _password,
                                label: 'Mật khẩu',
                                hint: 'Tạo mật khẩu',
                                enabled: enabled,
                                newPassword: true,
                                validator: AuthValidators.password),
                            const SizedBox(height: 16),
                            AuthPasswordField(
                                controller: _confirmation,
                                label: 'Xác nhận mật khẩu',
                                hint: 'Nhập lại mật khẩu',
                                enabled: enabled,
                                newPassword: true,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Vui lòng xác nhận mật khẩu';
                                  }
                                  return value == _password.text
                                      ? null
                                      : 'Mật khẩu xác nhận chưa khớp';
                                }),
                            const SizedBox(height: 24),
                            AppButton(
                                label: 'Đăng ký',
                                isLoading: !enabled,
                                onPressed: enabled ? _register : null),
                            if (!enabled) ...[
                              const SizedBox(height: 12),
                              Semantics(
                                liveRegion: true,
                                child: const Text(
                                  'Đang gửi yêu cầu xác thực. Vui lòng chờ…',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ]))),
              const SizedBox(height: 16),
              Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Đã có tài khoản?'),
                    TextButton(
                        onPressed: enabled
                            ? () => Navigator.of(context)
                                .pushNamedAndRemoveUntil('/login', (_) => false)
                            : null,
                        child: const Text('Đăng nhập')),
                  ]),
            ]);
      });
}
