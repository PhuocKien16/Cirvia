import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/config/app_config.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/models/post_model.dart';
import '../controllers/post_controller.dart';

class EditPostScreen extends StatefulWidget {
  final PostModel post;
  final AuthController authController;
  final PostController postController;

  const EditPostScreen({
    super.key,
    required this.post,
    required this.authController,
    required this.postController,
  });

  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  late final TextEditingController _textController;
  final _imagePicker = ImagePicker();
  File? _selectedNewImage;
  String? _existingImageUrl;
  bool _removeImage = false;
  String? _selectedLocation;
  int _charCount = 0;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.post.text);
    _existingImageUrl = widget.post.imageUrl;
    _selectedLocation = widget.post.locationName;
    _charCount = widget.post.text.length;

    _textController.addListener(() {
      setState(() {
        _charCount = _textController.text.length;
      });
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  String _resolveImageUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final base = AppConfig.apiBaseUrl.replaceAll('/api/v1', '');
    return '$base$path';
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          _selectedNewImage = File(picked.path);
          _removeImage = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể chọn ảnh: ${e.toString()}')),
        );
      }
    }
  }

  void _clearImage() {
    setState(() {
      _selectedNewImage = null;
      _existingImageUrl = null;
      _removeImage = true;
    });
  }

  void _promptLocation() {
    final locationController = TextEditingController(text: _selectedLocation ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chỉnh sửa vị trí', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: locationController,
          decoration: const InputDecoration(
            hintText: 'Nhập địa điểm (ví dụ: Bãi biển Mỹ Khê)',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _selectedLocation = locationController.text.trim().isEmpty ? null : locationController.text.trim();
              });
              Navigator.of(ctx).pop();
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(80, 36)),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSubmit() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập nội dung bài viết')),
      );
      return;
    }

    final updated = await widget.postController.updatePost(
      id: widget.post.id,
      text: text,
      newImageFile: _selectedNewImage,
      currentImageUrl: _existingImageUrl,
      removeImage: _removeImage,
      locationName: _selectedLocation,
    );

    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã cập nhật bài viết thành công!'),
          backgroundColor: AppTheme.primaryColor,
        ),
      );
      Navigator.of(context).pop(updated);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cập nhật thất bại: ${widget.postController.errorMessage ?? "Lỗi không xác định"}'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authController.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceColor,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_back, size: 20, color: AppTheme.textPrimaryColor),
              onPressed: () => Navigator.of(context).pop(),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
        title: const Text(
          'Chỉnh sửa bài viết',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryColor,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Author Row
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppTheme.mintBackground,
                          child: Text(
                            (user?.displayName ?? widget.post.authorDisplayName).isNotEmpty
                                ? (user?.displayName ?? widget.post.authorDisplayName)[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.displayName ?? widget.post.authorDisplayName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.backgroundColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.borderColor),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.public, size: 12, color: AppTheme.textSecondaryColor),
                                  SizedBox(width: 4),
                                  Text(
                                    'Công khai',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Text Input
                    TextField(
                      controller: _textController,
                      maxLines: null,
                      minLines: 4,
                      maxLength: 3000,
                      decoration: const InputDecoration(
                        hintText: 'Bạn muốn thay đổi nội dung gì?',
                        border: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        counterText: '',
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.45,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Character counter
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$_charCount / 3000 ký tự',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Image Preview (New selected image takes precedence over existing image)
                    if (_selectedNewImage != null) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.file(
                              _selectedNewImage!,
                              width: double.infinity,
                              height: 220,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: GestureDetector(
                              onTap: _clearImage,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close, size: 18, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ] else if (!_removeImage && _existingImageUrl != null && _existingImageUrl!.isNotEmpty) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.network(
                              _resolveImageUrl(_existingImageUrl!),
                              width: double.infinity,
                              height: 220,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                height: 160,
                                color: AppTheme.backgroundColor,
                                child: const Center(
                                  child: Icon(Icons.broken_image, size: 40, color: AppTheme.textSecondaryColor),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: GestureDetector(
                              onTap: _clearImage,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close, size: 18, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Location tag
                    if (_selectedLocation != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.mintBackground,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.primaryColor.withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_on, size: 16, color: AppTheme.primaryColor),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _selectedLocation!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.primaryColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedLocation = null;
                                });
                              },
                              child: const Icon(Icons.close, size: 16, color: AppTheme.primaryColor),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Action buttons row
                    Row(
                      children: [
                        _buildActionTool(
                          icon: Icons.image_outlined,
                          label: (_selectedNewImage != null || (!_removeImage && _existingImageUrl != null))
                              ? 'Đổi ảnh'
                              : 'Thêm ảnh',
                          onTap: () => _pickImage(ImageSource.gallery),
                        ),
                        const SizedBox(width: 10),
                        _buildActionTool(
                          icon: Icons.camera_alt_outlined,
                          label: 'Chụp ảnh',
                          onTap: () => _pickImage(ImageSource.camera),
                        ),
                        const SizedBox(width: 10),
                        _buildActionTool(
                          icon: Icons.location_on_outlined,
                          label: _selectedLocation != null ? 'Sửa vị trí' : 'Vị trí',
                          onTap: _promptLocation,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Submit Button
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppTheme.surfaceColor,
                border: Border(top: BorderSide(color: AppTheme.borderColor)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListenableBuilder(
                    listenable: widget.postController,
                    builder: (context, _) {
                      final isUpdating = widget.postController.isCreating;
                      return ElevatedButton(
                        onPressed: isUpdating ? null : _handleSubmit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                        child: isUpdating
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  Icon(Icons.check, size: 18, color: Colors.white),
                                  SizedBox(width: 8),
                                  Text(
                                    'Lưu thay đổi',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                                  ),
                                ],
                              ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionTool({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.backgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: AppTheme.primaryColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

