import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../controllers/password_recovery_controller.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_otp_field.dart';
import '../widgets/auth_password_field.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final PasswordRecoveryController controller;
  const ForgotPasswordScreen({super.key, required this.controller});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController(), _code = TextEditingController();
  final _password = TextEditingController(), _confirm = TextEditingController();
  final _emailForm = GlobalKey<FormState>(),
      _codeForm = GlobalKey<FormState>(),
      _passwordForm = GlobalKey<FormState>();
  late final Timer _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    for (final field in [_email, _code, _password, _confirm]) {
      field.clear();
      field.dispose();
    }
    widget.controller.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    if (!_emailForm.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await widget.controller.request(_email.text);
  }

  Future<void> _verify() async {
    if (!_codeForm.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (await widget.controller.verify(_code.text) && mounted) _code.clear();
  }

  Future<void> _reset() async {
    if (!_passwordForm.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (await widget.controller.reset(_password.text) && mounted) {
      TextInput.finishAutofillContext(shouldSave: false);
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
    }
  }

  void _editEmail() {
    for (final field in [_code, _password, _confirm]) {
      field.clear();
    }
    widget.controller.editEmail();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final step = controller.step;
        final emailStep = step == PasswordRecoveryStep.email;
        final codeStep = step == PasswordRecoveryStep.code;
        final title = emailStep
            ? 'Quên mật khẩu'
            : codeStep
                ? 'Xác thực email'
                : 'Đặt lại mật khẩu';
        return PopScope(
            canPop: !controller.isBusy,
            child: AuthLayout(
                useAuthTheme: true,
                appBarTitle: title,
                formMaxWidth: 440,
                children: [
                  AuthVerificationIcon(
                      icon: emailStep
                          ? Icons.lock_reset
                          : codeStep
                              ? Icons.mark_email_read_outlined
                              : Icons.password_outlined),
                  AuthHeading(
                      title: title,
                      centered: emailStep || codeStep,
                      description: emailStep
                          ? 'Nhập email của tài khoản để yêu cầu mã đặt lại mật khẩu.'
                          : codeStep
                              ? 'Nhập mã 6 số nếu bạn đã nhận được email từ Cirvia.'
                              : 'Chọn mật khẩu mới. Bạn sẽ cần đăng nhập lại trên các thiết bị.'),
                  if (!emailStep && codeStep) ...[
                    Text(controller.maskedEmail,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    Text(controller.message ?? '',
                        style: TextStyle(
                            height: 1.5,
                            color:
                                CommunityTheme.of(context).textSecondaryColor)),
                    const SizedBox(height: 20),
                  ],
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: AutofillGroup(
                              onDisposeAction: AutofillContextAction.cancel,
                              child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (controller.error != null)
                                      AuthMessage(controller.error!),
                                    if (emailStep)
                                      Form(
                                          key: _emailForm,
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                AppTextField(
                                                    controller: _email,
                                                    label: 'Email',
                                                    hint:
                                                        'Nhập email của tài khoản',
                                                    enabled: !controller.isBusy,
                                                    keyboardType: TextInputType
                                                        .emailAddress,
                                                    autocorrect: false,
                                                    enableSuggestions: false,
                                                    autofillHints: const [
                                                      AutofillHints.email
                                                    ],
                                                    validator:
                                                        AuthValidators.email,
                                                    prefixIcon: const Icon(
                                                        Icons.mail_outline)),
                                                const SizedBox(height: 20),
                                                AppButton(
                                                    label: 'Gửi mã xác thực',
                                                    isLoading:
                                                        controller.isBusy,
                                                    onPressed: controller.isBusy
                                                        ? null
                                                        : _request),
                                              ])),
                                    if (codeStep)
                                      Form(
                                          key: _codeForm,
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                AuthOtpField(
                                                    controller: _code,
                                                    enabled:
                                                        !controller.isBusy),
                                                const SizedBox(height: 20),
                                                TextButton(
                                                    onPressed: controller
                                                                .isBusy ||
                                                            controller
                                                                    .resendSeconds >
                                                                0
                                                        ? null
                                                        : () async {
                                                            if (await controller
                                                                    .resend() &&
                                                                mounted) {
                                                              _code.clear();
                                                            }
                                                          },
                                                    child: Text(controller
                                                                .resendSeconds >
                                                            0
                                                        ? 'Gửi lại mã sau ${controller.resendSeconds}s'
                                                        : 'Gửi lại mã')),
                                                const SizedBox(height: 12),
                                                AppButton(
                                                    label: 'Xác nhận mã',
                                                    isLoading:
                                                        controller.isBusy,
                                                    onPressed: controller.isBusy
                                                        ? null
                                                        : _verify),
                                                const SizedBox(height: 8),
                                              ])),
                                    if (!emailStep && !codeStep)
                                      Form(
                                          key: _passwordForm,
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                if (controller.grantExpired)
                                                  const AuthMessage(
                                                      'Quyền đặt lại mật khẩu đã hết hạn. Vui lòng xác thực lại email.'),
                                                AuthPasswordField(
                                                    controller: _password,
                                                    label: 'Mật khẩu mới',
                                                    textInputAction:
                                                        TextInputAction.next,
                                                    newPassword: true,
                                                    enabled: !controller.isBusy,
                                                    validator: AuthValidators
                                                        .newPassword),
                                                const SizedBox(height: 16),
                                                AuthPasswordField(
                                                    controller: _confirm,
                                                    label:
                                                        'Xác nhận mật khẩu mới',
                                                    newPassword: true,
                                                    enabled: !controller.isBusy,
                                                    validator: (value) => value ==
                                                                null ||
                                                            value.isEmpty
                                                        ? 'Vui lòng xác nhận mật khẩu mới'
                                                        : value !=
                                                                _password.text
                                                            ? 'Mật khẩu xác nhận chưa khớp'
                                                            : null),
                                                const SizedBox(height: 20),
                                                AppButton(
                                                    label: 'Đặt lại mật khẩu',
                                                    isLoading:
                                                        controller.isBusy,
                                                    onPressed: controller
                                                                .isBusy ||
                                                            controller
                                                                .grantExpired
                                                        ? null
                                                        : _reset),
                                              ])),
                                  ])))),
                  const SizedBox(height: 16),
                  if (codeStep)
                    Text(
                        'Mã có hiệu lực 5 phút sau khi được gửi. Không chia sẻ mã với bất kỳ ai.',
                        style: TextStyle(
                            height: 1.5,
                            fontSize: 13,
                            color:
                                CommunityTheme.of(context).textSecondaryColor)),
                  if (!emailStep)
                    TextButton(
                        onPressed: controller.isBusy ? null : _editEmail,
                        child: const Text('Quay lại nhập email')),
                  TextButton(
                      onPressed: controller.isBusy
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Quay lại đăng nhập')),
                ]));
      });
}
