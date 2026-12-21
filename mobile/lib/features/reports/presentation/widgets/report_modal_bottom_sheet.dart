import 'package:flutter/material.dart';
import '../../../../app/di/service_locator.dart';
import '../../../../core/network/api_client.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../domain/models/report_reason.dart';
import '../../domain/models/report_target_type.dart';

class ReportModalBottomSheet extends StatefulWidget {
  final ReportTargetType targetType;
  final int targetId;
  final String targetAuthorName;
  final String? targetSnippet;

  const ReportModalBottomSheet({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.targetAuthorName,
    this.targetSnippet,
  });

  static Future<void> show(
    BuildContext context, {
    required ReportTargetType targetType,
    required int targetId,
    required String targetAuthorName,
    String? targetSnippet,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ReportModalBottomSheet(
        targetType: targetType,
        targetId: targetId,
        targetAuthorName: targetAuthorName,
        targetSnippet: targetSnippet,
      ),
    );
  }

  @override
  State<ReportModalBottomSheet> createState() => _ReportModalBottomSheetState();
}

class _ReportModalBottomSheetState extends State<ReportModalBottomSheet> {
  final TextEditingController _detailController = TextEditingController();
  ReportReason _selectedReason = ReportReason.inappropriate;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _detailController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _detailController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final controller = ServiceLocator().reportController;
      await controller.submitReport(
        targetType: widget.targetType,
        targetId: widget.targetId,
        reason: _selectedReason,
        detail: _detailController.text.trim().isNotEmpty
            ? _detailController.text.trim()
            : null,
      );

      if (!mounted) return;

      // Close modal
      Navigator.of(context).pop();

      // Show success feedback
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Báo cáo của bạn đã được ghi nhận và đang chờ xem xét.',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: CommunityTheme.brandDark,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        if (e is ApiException) {
          _errorMessage = e.message;
        } else {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isPost = widget.targetType == ReportTargetType.post;
    final title = isPost ? 'Báo cáo bài viết' : 'Báo cáo bình luận';

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      margin: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: AppTheme.of(context).surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 4),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.flag_outlined,
                    color: CommunityTheme.of(context).primaryColor,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.of(context).textPrimaryColor,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close,
                        color: AppTheme.of(context).textSecondaryColor),
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: AppTheme.of(context).dividerColor),

            // Scrollable Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Target Preview Box
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.of(context).backgroundColor,
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: AppTheme.of(context).borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isPost
                                    ? Icons.article_outlined
                                    : Icons.chat_bubble_outline,
                                size: 16,
                                color: AppTheme.of(context).textSecondaryColor,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Tác giả: ${widget.targetAuthorName}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        AppTheme.of(context).textPrimaryColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (widget.targetSnippet != null &&
                              widget.targetSnippet!.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              widget.targetSnippet!.trim(),
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.of(context).textSecondaryColor,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Section Heading
                    Text(
                      'Tại sao bạn muốn báo cáo nội dung này?',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.of(context).textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Báo cáo của bạn sẽ được đội ngũ kiểm duyệt xử lý theo Tiêu chuẩn cộng đồng.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.of(context).textSecondaryColor,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Error Banner if submission failed
                    if (_errorMessage != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color:
                              AppTheme.of(context).errorColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: AppTheme.of(context)
                                  .errorColor
                                  .withOpacity(0.3)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: AppTheme.of(context).errorColor,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: TextStyle(
                                  color: AppTheme.of(context).errorColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // 6 Reasons Radio Group
                    ...ReportReason.values.map((reason) {
                      final isSelected = _selectedReason == reason;
                      return InkWell(
                        onTap: _isSubmitting
                            ? null
                            : () {
                                setState(() {
                                  _selectedReason = reason;
                                  _errorMessage = null;
                                });
                              },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? CommunityTheme.of(context)
                                    .primaryColor
                                    .withValues(alpha: 0.06)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Radio<ReportReason>(
                                value: reason,
                                groupValue: _selectedReason,
                                activeColor:
                                    CommunityTheme.of(context).primaryColor,
                                onChanged: _isSubmitting
                                    ? null
                                    : (val) {
                                        if (val != null) {
                                          setState(() {
                                            _selectedReason = val;
                                            _errorMessage = null;
                                          });
                                        }
                                      },
                              ),
                              Expanded(
                                child: Text(
                                  reason.displayName,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color:
                                        AppTheme.of(context).textPrimaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: 16),

                    // Additional Detail Input
                    Text(
                      'Chi tiết bổ sung (tùy chọn)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.of(context).textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _detailController,
                      enabled: !_isSubmitting,
                      maxLines: 3,
                      maxLength: 1000,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                              color: CommunityTheme.of(context).primaryColor,
                              width: 1.5),
                        ),
                        hintText:
                            'Cung cấp thêm chi tiết để giúp kiểm duyệt viên hiểu rõ hơn...',
                        hintStyle: TextStyle(
                            fontSize: 13,
                            color: AppTheme.of(context).textSecondaryColor),
                        counterText:
                            '${_detailController.text.length} / 1000 ký tự',
                        counterStyle: TextStyle(
                            fontSize: 11,
                            color: AppTheme.of(context).textSecondaryColor),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Divider(height: 1, color: AppTheme.of(context).dividerColor),

            // Actions footer
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            AppTheme.of(context).textSecondaryColor,
                        side:
                            BorderSide(color: AppTheme.of(context).borderColor),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _handleSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CommunityTheme.brandBlue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Gửi báo cáo',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
