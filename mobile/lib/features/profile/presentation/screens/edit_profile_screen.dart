import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/profile_controller.dart';

class EditProfileScreen extends StatefulWidget {
  final AuthController authController;
  final ProfileController profileController;
  const EditProfileScreen(
      {super.key,
      required this.authController,
      required this.profileController});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _bio;
  File? _avatar;
  String? _loadError;
  bool _loading = true;
  int? _userId;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _bio = TextEditingController();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      await widget.authController.refreshCurrentUser();
      if (!mounted) return;
      final user = widget.authController.currentUser;
      if (user == null) throw Exception('Phiên đăng nhập đã kết thúc.');
      _userId = user.id;
      _name.text = user.displayName;
      _bio.text = user.bio ?? '';
    } catch (e) {
      if (mounted) _loadError = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final selected = await ImagePicker().pickImage(source: source);
      if (selected == null || !mounted) return;
      final file = File(selected.path);
      final error = await widget.profileController.validateAvatar(file);
      if (!mounted) return;
      if (error != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
      } else {
        setState(() => _avatar = file);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Không thể chọn ảnh. Vui lòng kiểm tra quyền truy cập và thử lại.')));
      }
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() ||
        widget.profileController.isSavingProfile) {
      return;
    }
    final user = await widget.profileController.updateProfile(
      displayName: _name.text,
      bio: _bio.text,
      newAvatarFile: _avatar,
    );
    if (!mounted) return;
    if (user != null &&
        widget.authController.currentUser?.id == _userId &&
        user.id == _userId) {
      widget.authController.updateCurrentUser(user);
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã cập nhật hồ sơ.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
        data: CommunityTheme.scoped(Theme.of(context)),
        child: ListenableBuilder(
            listenable: widget.profileController,
            builder: (context, _) {
              final saving = widget.profileController.isSavingProfile;
              final user = widget.authController.currentUser;
              return PopScope(
                canPop: !saving,
                child: Scaffold(
                  backgroundColor: CommunityTheme.of(context).backgroundColor,
                  appBar: AppBar(title: const Text('Chỉnh sửa hồ sơ')),
                  body: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _loadError != null
                          ? Center(
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                  Text(_loadError!,
                                      textAlign: TextAlign.center),
                                  TextButton(
                                      onPressed: _load,
                                      child: const Text('Thử lại')),
                                ]))
                          : Form(
                              key: _form,
                              child: ListView(
                                  padding: const EdgeInsets.all(20),
                                  children: [
                                    Center(
                                        child: Container(
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                    color: CommunityTheme.of(
                                                            context)
                                                        .primarySoft,
                                                    width: 2.5)),
                                            child: ProfileAvatar(
                                                displayName:
                                                    user?.displayName ?? '',
                                                avatarId: user?.avatarId,
                                                localFile: _avatar,
                                                backgroundColor:
                                                    CommunityTheme.of(context)
                                                        .primarySoft,
                                                foregroundColor:
                                                    CommunityTheme.of(context)
                                                        .primaryColor,
                                                radius: 48))),
                                    const SizedBox(height: 12),
                                    Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          TextButton.icon(
                                              onPressed: saving
                                                  ? null
                                                  : () => _pick(
                                                      ImageSource.gallery),
                                              icon: const Icon(
                                                  Icons.photo_library_outlined,
                                                  size: 19),
                                              label: const Text('Thư viện')),
                                          const SizedBox(width: 8),
                                          TextButton.icon(
                                              onPressed: saving
                                                  ? null
                                                  : () =>
                                                      _pick(ImageSource.camera),
                                              icon: const Icon(
                                                  Icons.camera_alt_outlined,
                                                  size: 19),
                                              label: const Text('Máy ảnh')),
                                        ]),
                                    Text('JPEG, PNG, WebP · Tối đa 5 MiB',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: CommunityTheme.of(context)
                                                .textMutedColor)),
                                    const SizedBox(height: 24),
                                    TextFormField(
                                        controller: _name,
                                        enabled: !saving,
                                        maxLength: 50,
                                        decoration: const InputDecoration(
                                            labelText: 'Tên hiển thị'),
                                        validator: (v) =>
                                            v == null || v.trim().isEmpty
                                                ? 'Vui lòng nhập tên hiển thị.'
                                                : v.length > 50
                                                    ? 'Tối đa 50 ký tự.'
                                                    : null),
                                    const SizedBox(height: 16),
                                    TextFormField(
                                        controller: _bio,
                                        enabled: !saving,
                                        maxLength: 300,
                                        minLines: 3,
                                        maxLines: 6,
                                        decoration: const InputDecoration(
                                            labelText: 'Tiểu sử'),
                                        validator: (v) => (v?.length ?? 0) > 300
                                            ? 'Tối đa 300 ký tự.'
                                            : null),
                                    if (widget.profileController
                                            .profileUpdateError !=
                                        null)
                                      Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12),
                                          child: Text(
                                              widget.profileController
                                                  .profileUpdateError!,
                                              style: TextStyle(
                                                  color:
                                                      CommunityTheme.of(context)
                                                          .destructiveColor))),
                                    const SizedBox(height: 16),
                                    FilledButton(
                                        onPressed: saving ? null : _save,
                                        child: saving
                                            ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                        color: CommunityTheme
                                                            .onBrand,
                                                        strokeWidth: 2))
                                            : const Text('Lưu thay đổi')),
                                  ])),
                ),
              );
            }));
  }
}
