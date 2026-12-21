import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/config/app_config.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/community_page.dart';
import '../../../../shared/widgets/community_list_state.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/models/post_model.dart';
import '../../domain/models/post_image_input.dart';
import '../controllers/post_controller.dart';

/// Create and edit share presentation and the existing single-image contract.
/// Text length matches Create/UpdatePostRequest's UTF-16 @Size(max = 3000).
class PostComposer extends StatefulWidget {
  final AuthController authController;
  final PostController postController;
  final PostModel? post;
  final ImagePicker? imagePicker;
  const PostComposer(
      {super.key,
      required this.authController,
      required this.postController,
      this.post,
      this.imagePicker});
  @override
  State<PostComposer> createState() => _PostComposerState();
}

class _PostComposerState extends State<PostComposer> {
  static const _textLimit = 3000;
  late final _picker = widget.imagePicker ?? ImagePicker();
  late final TextEditingController _text;
  late final int? _ownerId;
  late final List<PostImageInput> _images;
  String? _location, _error;
  bool _pickerError = false;
  bool _submitting = false, _picking = false;
  bool _allowExit = false, _confirming = false, _touched = false;
  bool get _edit => widget.post != null;
  bool get _sameUser => widget.authController.currentUser?.id == _ownerId;
  bool get _authorized =>
      _ownerId != null &&
      _sameUser &&
      (!_edit || (widget.post!.authorId == _ownerId && !widget.post!.isHidden));
  bool get _busy => _submitting || widget.postController.isCreating;
  bool get _dirty =>
      _text.text != (widget.post?.text ?? '') ||
      _imagesChanged ||
      _location != widget.post?.locationName;
  bool get _imagesChanged {
    final original = widget.post?.orderedImageUrls ?? const <String>[];
    return original.length != _images.length ||
        List.generate(
                _images.length,
                (i) =>
                    _images[i].file != null ||
                    (i < original.length && _images[i].url != original[i]))
            .any((changed) => changed);
  }

  String? get _validation {
    if (_text.text.trim().length > _textLimit) {
      return 'Bài viết tối đa 3.000 ký tự.';
    }
    if (_touched && _text.text.trim().isEmpty) {
      return 'Vui lòng nhập nội dung bài viết.';
    }
    return null;
  }

  bool get _valid =>
      _text.text.trim().isNotEmpty && _text.text.trim().length <= _textLimit;

  @override
  void initState() {
    super.initState();
    _ownerId = widget.authController.currentUser?.id;
    _location = widget.post?.locationName;
    _images = (widget.post?.orderedImageUrls ?? const <String>[])
        .map(PostImageInput.remote)
        .toList();
    _text = TextEditingController(text: widget.post?.text ?? '');
    _text.addListener(_textChanged);
  }

  void _textChanged() {
    setState(() {
      _touched = true;
    });
  }

  @override
  void dispose() {
    _text.removeListener(_textChanged);
    _text.dispose();
    super.dispose();
  }

  Future<void> _back(BuildContext pageContext) async {
    if (_busy || _confirming) return;
    if (!_dirty || !_sameUser) {
      Navigator.of(context).pop();
      return;
    }
    _confirming = true;
    final discard = await showDialog<bool>(
        context: pageContext,
        builder: (ctx) => AlertDialog(
                backgroundColor: CommunityTheme.of(context).surfaceColor,
                surfaceTintColor: Colors.transparent,
                title: const Text('Bỏ thay đổi?'),
                content: const Text(
                    'Nội dung bạn vừa nhập chưa được lưu. Bạn có chắc muốn thoát?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Tiếp tục chỉnh sửa')),
                  FilledButton(
                      key: const ValueKey('composer-discard'),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Bỏ thay đổi'))
                ]));
    _confirming = false;
    if (discard == true && mounted) _exit();
  }

  void _exit([Object? result]) {
    setState(() => _allowExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(result);
    });
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy || _picking || !_authorized) return;
    setState(() {
      _picking = true;
      _error = null;
      _pickerError = false;
    });
    try {
      final List<XFile> selected;
      if (source == ImageSource.gallery) {
        selected = await _picker.pickMultiImage(
            maxWidth: 1920, maxHeight: 1080, imageQuality: 85, limit: 5);
      } else {
        final image = await _picker.pickImage(
            source: source, maxWidth: 1920, maxHeight: 1080, imageQuality: 85);
        selected = [if (image != null) image];
      }
      if (selected.isNotEmpty && mounted && _sameUser) {
        setState(() {
          if (_images.length + selected.length > 5) {
            _error =
                'Mỗi bài viết tối đa 5 ảnh. Bạn có thể chọn thêm ${5 - _images.length} ảnh.';
            _pickerError = true;
          } else {
            _images.addAll(selected
                .map((image) => PostImageInput.local(File(image.path))));
          }
        });
      }
    } catch (_) {
      if (mounted && _sameUser) {
        setState(() {
          _error =
              'Không thể chọn ảnh. Vui lòng kiểm tra quyền truy cập và thử lại.';
          _pickerError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _chooseImage(BuildContext pageContext) async {
    final source = await showModalBottomSheet<ImageSource>(
        context: pageContext,
        backgroundColor: CommunityTheme.of(context).surfaceColor,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Thư viện ảnh'),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
              ListTile(
                  leading: const Icon(Icons.camera_alt_outlined),
                  title: const Text('Máy ảnh'),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera)),
            ])));
    if (source != null && mounted) await _pick(source);
  }

  Future<void> _editLocation(BuildContext pageContext) async {
    final location = await showDialog<String>(
        context: pageContext,
        builder: (_) => _LocationDialog(initialValue: _location ?? ''));
    if (mounted && location != null && _sameUser) {
      setState(() => _location = location.isEmpty ? null : location);
    }
  }

  Future<void> _submit() async {
    if (_busy || _picking || !_authorized || !_valid) return;
    setState(() {
      _submitting = true;
      _error = null;
      _pickerError = false;
    });
    final PostModel? result;
    if (_edit) {
      result = await widget.postController.updatePost(
          id: widget.post!.id,
          text: _text.text.trim(),
          images: List.unmodifiable(_images),
          locationName: _location);
    } else {
      result = await widget.postController.createPost(
          text: _text.text.trim(),
          images: List.unmodifiable(_images),
          locationName: _location);
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!_sameUser) return;
    if (result == null) {
      setState(() => _error = widget.postController.errorMessage ??
          'Chưa thể lưu bài viết. Vui lòng thử lại.');
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_edit ? 'Đã lưu thay đổi.' : 'Bài viết đã được lưu.')));
    _exit(_edit ? result : true);
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => ListenableBuilder(
          listenable:
              Listenable.merge([widget.authController, widget.postController]),
          builder: (context, _) {
            final user = widget.authController.currentUser;
            final scale =
                MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0);
            return PopScope<Object?>(
                canPop: (!_dirty && !_busy) || _allowExit || !_sameUser,
                onPopInvokedWithResult: (didPop, result) {
                  if (!didPop) _back(context);
                },
                child: Scaffold(
                  backgroundColor: CommunityTheme.of(context).surfaceColor,
                  appBar: AppBar(
                      backgroundColor: CommunityTheme.of(context).surfaceColor,
                      centerTitle: true,
                      titleSpacing: 0,
                      leadingWidth: 96,
                      toolbarHeight: 56 * scale,
                      leading: Align(
                          alignment: Alignment.centerLeft,
                          child: BackButton(
                              onPressed: _busy ? null : () => _back(context))),
                      title: Text(_edit ? 'Chỉnh sửa bài viết' : 'Tạo bài viết',
                          key: const ValueKey('composer-title'),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color:
                                  CommunityTheme.of(context).textPrimaryColor)),
                      actions: [
                        SizedBox(
                            width: 96,
                            child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                    0, 4 * scale, 8, 4 * scale),
                                child: SizedBox(
                                    height: 48 * scale,
                                    child: FilledButton(
                                        key: const ValueKey('composer-submit'),
                                        style: FilledButton.styleFrom(
                                            backgroundColor:
                                                CommunityTheme.brandBlue,
                                            foregroundColor:
                                                CommunityTheme.onBrand,
                                            disabledBackgroundColor:
                                                CommunityTheme.of(context).dark
                                                    ? CommunityTheme.of(context)
                                                        .borderColor
                                                    : CommunityTheme.of(context)
                                                        .borderSoftColor,
                                            disabledForegroundColor:
                                                CommunityTheme.of(context)
                                                    .textMutedColor,
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10)),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 4),
                                            textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                        onPressed: !_authorized || !_valid || _busy || _picking ? null : _submit,
                                        child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: CommunityTheme.onBrand)) : Text(_edit ? 'Lưu thay đổi' : 'Đăng bài', textAlign: TextAlign.center, maxLines: 3)))))
                      ]),
                  body: !_authorized
                      ? const CommunityListState(
                          message:
                              'Bạn không thể chỉnh sửa hoặc đăng bài trong phiên này.')
                      : SafeArea(
                          top: false,
                          child: SingleChildScrollView(
                              key: const ValueKey('composer-scroll'),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(children: [
                                      ProfileAvatar(
                                          displayName: user!.displayName,
                                          avatarId: user.avatarId,
                                          radius: 24,
                                          backgroundColor:
                                              CommunityTheme.of(context)
                                                  .primarySoft,
                                          foregroundColor:
                                              CommunityTheme.of(context)
                                                  .primaryColor),
                                      const SizedBox(width: 12),
                                      Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                            Text(user.displayName,
                                                key: const ValueKey(
                                                    'composer-author'),
                                                style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                    height: 1.4,
                                                    color: CommunityTheme.of(
                                                            context)
                                                        .textPrimaryColor)),
                                            const SizedBox(height: 4),
                                            Row(children: [
                                              Icon(Icons.public_outlined,
                                                  size: 16,
                                                  color:
                                                      CommunityTheme.of(context)
                                                          .textSecondaryColor),
                                              const SizedBox(width: 5),
                                              Flexible(
                                                  child: Text(
                                                      'Bảng tin cộng đồng',
                                                      style: TextStyle(
                                                          fontSize: 12,
                                                          color: CommunityTheme
                                                                  .of(context)
                                                              .textSecondaryColor)))
                                            ])
                                          ]))
                                    ]),
                                    const SizedBox(height: 12),
                                    TextField(
                                        key: const ValueKey('composer-text'),
                                        controller: _text,
                                        readOnly: _busy,
                                        minLines: 6,
                                        maxLines: 12,
                                        keyboardType: TextInputType.multiline,
                                        textInputAction:
                                            TextInputAction.newline,
                                        style: TextStyle(
                                            fontSize: 17,
                                            height: 1.55,
                                            color: CommunityTheme.of(context)
                                                .textPrimaryColor),
                                        decoration: InputDecoration(
                                            hintText:
                                                'Bạn muốn chia sẻ điều gì hôm nay?',
                                            hintStyle: TextStyle(
                                                color:
                                                    CommunityTheme.of(context)
                                                        .textMutedColor,
                                                fontSize: 16.5),
                                            filled: false,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    vertical: 8),
                                            counterText:
                                                '${_text.text.trim().length}/$_textLimit',
                                            errorText: _validation,
                                            errorMaxLines: 3,
                                            counterStyle: TextStyle(
                                                fontSize: 12,
                                                color:
                                                    CommunityTheme.of(context)
                                                        .textMutedColor),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            errorBorder: InputBorder.none,
                                            focusedErrorBorder:
                                                InputBorder.none)),
                                    Divider(
                                        height: 24,
                                        color: CommunityTheme.of(context)
                                            .borderSoftColor),
                                    Text('Thêm vào bài viết',
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: CommunityTheme.of(context)
                                                .textSecondaryColor)),
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                        key: const ValueKey('composer-image'),
                                        onPressed: _busy ||
                                                _picking ||
                                                _images.length >= 5
                                            ? null
                                            : () => _chooseImage(context),
                                        icon: const Icon(
                                            Icons.add_photo_alternate_outlined),
                                        label: Text(_picking
                                            ? 'Đang chọn ảnh…'
                                            : 'Ảnh (${_images.length}/5)'),
                                        style: OutlinedButton.styleFrom(
                                            backgroundColor:
                                                CommunityTheme.of(context)
                                                    .primaryTint,
                                            foregroundColor:
                                                CommunityTheme.of(context)
                                                    .primaryColor,
                                            side: BorderSide(
                                                color:
                                                    CommunityTheme.of(context)
                                                        .primarySoft))),
                                    const SizedBox(height: 8),
                                    Text(
                                        'Tối đa 5 ảnh · JPEG, PNG, WebP · 5 MiB/ảnh',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            fontSize: 12,
                                            height: 1.4,
                                            color: CommunityTheme.of(context)
                                                .textSecondaryColor)),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                        height: 112 +
                                            MediaQuery.textScalerOf(context)
                                                .scale(20),
                                        child: ReorderableListView.builder(
                                          key:
                                              const ValueKey('composer-photos'),
                                          scrollDirection: Axis.horizontal,
                                          buildDefaultDragHandles: false,
                                          itemCount: _images.length,
                                          onReorderItem: (from, to) {
                                            if (_busy || _picking) return;
                                            setState(() {
                                              _images.insert(
                                                  to, _images.removeAt(from));
                                            });
                                          },
                                          footer: _images.length >= 5
                                              ? null
                                              : Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          right: 8),
                                                  child: SizedBox(
                                                      width: 104,
                                                      height: 104,
                                                      child: Align(
                                                          alignment: Alignment
                                                              .topCenter,
                                                          child: _AddPhotoTile(
                                                              onTap: _busy ||
                                                                      _picking
                                                                  ? null
                                                                  : () => _chooseImage(
                                                                      context))))),
                                          itemBuilder: (context, index) =>
                                              ReorderableDelayedDragStartListener(
                                                  key: ValueKey(_images[index]),
                                                  index: index,
                                                  enabled: !_busy && !_picking,
                                                  child: SizedBox(
                                                      width: 112,
                                                      child: Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .only(
                                                                  right: 8),
                                                          child: Column(
                                                              children: [
                                                                Semantics(
                                                                    label:
                                                                        'Ảnh ${index + 1} trong ${_images.length}. Giữ để sắp xếp.',
                                                                    child: PostMediaPreview(
                                                                        file: _images[index]
                                                                            .file,
                                                                        imageUrl:
                                                                            _images[index]
                                                                                .url,
                                                                        compact:
                                                                            true,
                                                                        index:
                                                                            index,
                                                                        onRemove: _busy ||
                                                                                _picking
                                                                            ? null
                                                                            : () =>
                                                                                setState(() => _images.removeAt(index)))),
                                                                const SizedBox(
                                                                    height: 4),
                                                                Text(
                                                                    'Ảnh ${index + 1}',
                                                                    maxLines: 1,
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis,
                                                                    style: TextStyle(
                                                                        fontSize:
                                                                            12,
                                                                        color: CommunityTheme.of(context)
                                                                            .textSecondaryColor)),
                                                              ])))),
                                        )),
                                    if (_busy &&
                                        widget.postController
                                                .uploadProgressLabel !=
                                            null) ...[
                                      const LinearProgressIndicator(),
                                      Text(
                                          widget.postController
                                              .uploadProgressLabel!,
                                          key: const ValueKey(
                                              'composer-upload-progress'),
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: CommunityTheme.of(context)
                                                  .textSecondaryColor)),
                                    ],
                                    const SizedBox(height: 8),
                                    OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                            backgroundColor:
                                                CommunityTheme.of(context)
                                                    .surfaceColor,
                                            foregroundColor: _location != null
                                                ? CommunityTheme.of(context)
                                                    .primaryColor
                                                : CommunityTheme.of(context)
                                                    .textSecondaryColor,
                                            side: BorderSide(
                                                color: _location != null
                                                    ? CommunityTheme.of(context)
                                                        .primarySoft
                                                    : CommunityTheme.of(context)
                                                            .dark
                                                        ? CommunityTheme.of(
                                                                context)
                                                            .borderColor
                                                        : CommunityTheme.of(
                                                                context)
                                                            .borderSoftColor)),
                                        onPressed: _busy
                                            ? null
                                            : () => _editLocation(context),
                                        icon: const Icon(
                                            Icons.location_on_outlined,
                                            size: 20),
                                        label: Text(
                                            _location ??
                                                'Vị trí (không bắt buộc)',
                                            textAlign: TextAlign.center)),
                                    if (_location != null)
                                      Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                              onPressed: _busy
                                                  ? null
                                                  : () => setState(
                                                      () => _location = null),
                                              child: const Text('Xóa vị trí'))),
                                    if (_error != null)
                                      Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12),
                                          child: Semantics(
                                              liveRegion: true,
                                              child: Column(children: [
                                                Text(_error!,
                                                    key: const ValueKey(
                                                        'composer-error'),
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                        color:
                                                            CommunityTheme.of(
                                                                    context)
                                                                .errorColor,
                                                        height: 1.4)),
                                                TextButton.icon(
                                                    onPressed: _busy || _picking
                                                        ? null
                                                        : _pickerError
                                                            ? () =>
                                                                _chooseImage(
                                                                    context)
                                                            : _valid
                                                                ? _submit
                                                                : null,
                                                    icon: const Icon(
                                                        Icons.refresh),
                                                    label:
                                                        const Text('Thử lại'))
                                              ]))),
                                    const SizedBox(height: 16),
                                    Container(
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                            color: CommunityTheme.of(context)
                                                .primaryTint,
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                        child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Icon(Icons.info_outline,
                                                  color:
                                                      CommunityTheme.of(context)
                                                          .primaryColor,
                                                  size: 20),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                  child: Text(
                                                      'Bài viết được chia sẻ trên bảng tin Cirvia khi đủ điều kiện hiển thị.',
                                                      style: TextStyle(
                                                          fontSize: 13,
                                                          height: 1.5,
                                                          color: CommunityTheme
                                                                  .of(context)
                                                              .primaryDarkColor)))
                                            ])),
                                  ]))),
                ));
          }));
}

class _LocationDialog extends StatefulWidget {
  final String initialValue;
  const _LocationDialog({required this.initialValue});
  @override
  State<_LocationDialog> createState() => _LocationDialogState();
}

class _LocationDialogState extends State<_LocationDialog> {
  late final _input = TextEditingController(text: widget.initialValue);
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          backgroundColor: CommunityTheme.of(context).surfaceColor,
          surfaceTintColor: Colors.transparent,
          title: const Text('Vị trí'),
          content: TextField(
              controller: _input,
              autofocus: true,
              decoration: InputDecoration(
                  labelText: 'Địa điểm',
                  hintText: 'Nhập địa điểm',
                  focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(
                          color: CommunityTheme.of(context).primaryColor)))),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy')),
            FilledButton(
                onPressed: () => Navigator.pop(context, _input.text.trim()),
                child: const Text('Lưu'))
          ]);
}

class PostMediaPreview extends StatelessWidget {
  final File? file;
  final String? imageUrl;
  final VoidCallback? onRemove;
  final bool compact;
  final int index;
  const PostMediaPreview(
      {super.key,
      this.file,
      this.imageUrl,
      this.onRemove,
      this.compact = false,
      this.index = 0});
  @override
  Widget build(BuildContext context) {
    final path = imageUrl;
    final remote = path != null &&
            !path.startsWith('http://') &&
            !path.startsWith('https://')
        ? '${AppConfig.apiBaseUrl.replaceAll('/api/v1', '')}$path'
        : path;
    Widget failed(BuildContext context, Object error, StackTrace? stack) =>
        Center(
            child: compact
                ? const Tooltip(
                    message: 'Không thể hiển thị ảnh',
                    child: Icon(Icons.broken_image_outlined))
                : Text('Không thể hiển thị ảnh. Bạn có thể thay hoặc gỡ ảnh.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: CommunityTheme.of(context).textSecondaryColor)));
    return Container(
        key: const ValueKey('composer-media-preview'),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: CommunityTheme.of(context).primaryTint,
            border: Border.all(color: CommunityTheme.of(context).primarySoft)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          SizedBox(
              height: compact ? 104 : 170,
              width: double.infinity,
              child: file != null
                  ? Image.file(file!,
                      fit: compact ? BoxFit.cover : BoxFit.contain,
                      cacheWidth: compact ? 320 : null,
                      errorBuilder: failed)
                  : Image.network(remote!,
                      fit: compact ? BoxFit.cover : BoxFit.contain,
                      cacheWidth: compact ? 320 : null,
                      errorBuilder: failed)),
          Positioned(
              top: 4,
              right: 4,
              child: IconButton.filledTonal(
                  key: ValueKey(index == 0
                      ? 'composer-remove-image'
                      : 'composer-remove-image-$index'),
                  style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.6),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(32, 32),
                      padding: const EdgeInsets.all(4)),
                  tooltip: 'Gỡ ảnh ${index + 1}',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded, size: 18))),
        ]));
  }
}

class _AddPhotoTile extends StatelessWidget {
  final VoidCallback? onTap;
  const _AddPhotoTile({this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      label: 'Thêm ảnh',
      child: SizedBox(
          width: 104,
          height: 104,
          child: CustomPaint(
              painter:
                  _DashedPhotoBorder(CommunityTheme.of(context).coverHighlight),
              child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                      key: const ValueKey('composer-add-photo'),
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(12),
                      child: Center(
                          child: Icon(Icons.add,
                              size: 30,
                              color: CommunityTheme.of(context)
                                  .primaryColor)))))));
}

class _DashedPhotoBorder extends CustomPainter {
  final Color color;
  const _DashedPhotoBorder(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(12)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      for (double start = 0; start < metric.length; start += 10) {
        canvas.drawPath(
            metric.extractPath(start, (start + 6).clamp(0, metric.length)),
            paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPhotoBorder oldDelegate) =>
      color != oldDelegate.color;
}
