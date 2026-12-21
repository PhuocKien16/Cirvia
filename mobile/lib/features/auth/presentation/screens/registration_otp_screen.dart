import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/app_button.dart';
import '../controllers/registration_controller.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_otp_field.dart';

class RegistrationOtpScreen extends StatefulWidget {
  final RegistrationController controller;
  const RegistrationOtpScreen({super.key, required this.controller});
  @override
  State<RegistrationOtpScreen> createState() => _RegistrationOtpScreenState();
}

class _RegistrationOtpScreenState extends State<RegistrationOtpScreen> {
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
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
    _code.clear();
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (await widget.controller.verify(_code.text) && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _resend() async {
    final sent = await widget.controller.resend();
    if (!sent || !mounted) return;
    _code.clear();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Đã gửi mã mới. Mã trước không còn hiệu lực.')));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final challenge = controller.challenge;
        final seconds = controller.resendSeconds;
        return PopScope(
            canPop: !controller.isBusy,
            child: AuthLayout(
                useAuthTheme: true,
                appBarTitle: 'Xác thực email',
                children: [
                  const AuthVerificationIcon(),
                  const AuthHeading(
                      centered: true,
                      title: 'Xác thực email',
                      description:
                          'Nhập mã xác thực gồm 6 chữ số được gửi đến email của bạn.'),
                  if (challenge != null) ...[
                    Text(challenge.maskedEmail,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, height: 1.5)),
                    const SizedBox(height: 12),
                    Text(challenge.message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            height: 1.5,
                            fontSize: 13,
                            color:
                                CommunityTheme.of(context).textSecondaryColor)),
                    const SizedBox(height: 20),
                  ],
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Form(
                              key: _form,
                              child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (controller.error != null)
                                      AuthMessage(controller.error!),
                                    AuthOtpField(
                                        controller: _code,
                                        enabled: !controller.isBusy),
                                    const SizedBox(height: 20),
                                    TextButton(
                                        onPressed: controller.isBusy ||
                                                seconds > 0 ||
                                                challenge == null
                                            ? null
                                            : _resend,
                                        child: Text(seconds > 0
                                            ? 'Gửi lại mã sau ${seconds}s'
                                            : 'Gửi lại mã')),
                                    const SizedBox(height: 12),
                                    AppButton(
                                        label: 'Xác nhận',
                                        isLoading: controller.isBusy,
                                        onPressed: controller.isBusy ||
                                                challenge == null
                                            ? null
                                            : _verify),
                                    const SizedBox(height: 8),
                                  ])))),
                  const SizedBox(height: 16),
                  Text('Mã có hiệu lực 5 phút. Không chia sẻ mã với bất kỳ ai.',
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color:
                              CommunityTheme.of(context).textSecondaryColor)),
                  TextButton(
                      onPressed: controller.isBusy
                          ? null
                          : () => Navigator.of(context)
                              .pushNamedAndRemoveUntil('/login', (_) => false),
                      child: const Text('Đã có tài khoản? Đăng nhập')),
                  TextButton(
                      onPressed: controller.isBusy
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Quay lại sửa email')),
                  Text(
                      'Nếu đăng ký lại cùng email, hãy chờ yêu cầu cũ hết hạn. Yêu cầu đang mở không bị ghi đè.',
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color:
                              CommunityTheme.of(context).textSecondaryColor)),
                ]));
      });
}
