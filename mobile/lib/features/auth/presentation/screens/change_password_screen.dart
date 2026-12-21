import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../settings/presentation/widgets/settings_page.dart';
import '../../../../shared/widgets/app_button.dart';
import '../controllers/change_password_controller.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_password_field.dart';

class ChangePasswordScreen extends StatefulWidget {
  final ChangePasswordController controller;
  const ChangePasswordScreen({super.key, required this.controller});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController(),
      _password = TextEditingController(),
      _confirm = TextEditingController();
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    for (final field in [_current, _password, _confirm]) {
      field.clear();
      field.dispose();
    }
    widget.controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (await widget.controller.change(_current.text, _password.text) &&
        mounted) {
      for (final field in [_current, _password, _confirm]) {
        field.clear();
      }
      TextInput.finishAutofillContext(shouldSave: false);
      // CirviaApp's existing session guard returns to a fresh Login and consumes
      // the password-updated notice once, avoiding a second competing redirect.
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        return SettingsPage(
            builder: (context) => PopScope(
                canPop: !controller.isBusy,
                child: AuthLayout(appBarTitle: 'Đổi mật khẩu', children: [
                  Align(
                      alignment: Alignment.centerLeft,
                      child: Icon(Icons.lock_reset,
                          size: 44,
                          color: CommunityTheme.of(context).primaryColor)),
                  const SizedBox(height: 20),
                  const _ChangePasswordHeading(
                      title: 'Bảo vệ tài khoản của bạn',
                      description:
                          'Nhập mật khẩu hiện tại và chọn mật khẩu mới. Sau khi cập nhật, bạn cần đăng nhập lại trên các thiết bị.'),
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: AutofillGroup(
                              onDisposeAction: AutofillContextAction.cancel,
                              child: Form(
                                  key: _form,
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (controller.error != null)
                                          Padding(
                                              padding: const EdgeInsets.only(
                                                  bottom: 16),
                                              child: Semantics(
                                                  liveRegion: true,
                                                  child: Text(controller.error!,
                                                      style: const TextStyle(
                                                          color: SettingsPage
                                                              .destructive,
                                                          height: 1.5)))),
                                        AuthPasswordField(
                                            controller: _current,
                                            label: 'Mật khẩu hiện tại',
                                            textInputAction:
                                                TextInputAction.next,
                                            enabled: controller.canSubmit,
                                            validator: (value) => value ==
                                                        null ||
                                                    value.isEmpty
                                                ? 'Vui lòng nhập mật khẩu hiện tại'
                                                : null),
                                        const SizedBox(height: 16),
                                        AuthPasswordField(
                                            controller: _password,
                                            label: 'Mật khẩu mới',
                                            textInputAction:
                                                TextInputAction.next,
                                            newPassword: true,
                                            enabled: controller.canSubmit,
                                            validator: (value) =>
                                                AuthValidators.newPassword(
                                                    value,
                                                    currentPassword:
                                                        _current.text)),
                                        const SizedBox(height: 16),
                                        AuthPasswordField(
                                            controller: _confirm,
                                            label: 'Xác nhận mật khẩu mới',
                                            newPassword: true,
                                            enabled: controller.canSubmit,
                                            validator: (value) => value ==
                                                        null ||
                                                    value.isEmpty
                                                ? 'Vui lòng xác nhận mật khẩu mới'
                                                : value != _password.text
                                                    ? 'Mật khẩu xác nhận chưa khớp'
                                                    : null),
                                        const SizedBox(height: 20),
                                        AppButton(
                                            label: 'Cập nhật mật khẩu',
                                            isLoading: controller.isBusy,
                                            onPressed: controller.canSubmit
                                                ? _submit
                                                : null),
                                      ]))))),
                ])));
      });
}

class _ChangePasswordHeading extends StatelessWidget {
  final String title, description;
  const _ChangePasswordHeading(
      {required this.title, required this.description});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: TextStyle(
                fontSize: 22,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: CommunityTheme.of(context).textPrimaryColor)),
        const SizedBox(height: 8),
        Text(description,
            style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: CommunityTheme.of(context).textSecondaryColor)),
      ]));
}
