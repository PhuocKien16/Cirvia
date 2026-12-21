import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';
import '../../../../shared/widgets/unicode_emoji_picker.dart';

/// Presentation only. The future authorized Story controller supplies media,
/// availability, progress and actions; this frame never loads or authorizes data.
class StoryViewerFrame extends StatefulWidget {
  final Object identity;
  final String displayName, ageLabel;
  final String? avatarUrl;
  final Widget media;
  final List<double> progress;
  final bool available, canReply, sending;
  final TextEditingController? replyController;
  final Future<bool> Function(String)? onReply;
  final VoidCallback onDismiss;
  final VoidCallback? onPrevious, onNext, onReplied;
  final ValueChanged<bool>? onPauseChanged;
  final Widget? ownerActions;
  StoryViewerFrame(
      {super.key,
      required this.identity,
      required this.displayName,
      required this.ageLabel,
      this.avatarUrl,
      required this.media,
      required List<double> progress,
      required this.onDismiss,
      this.available = true,
      this.canReply = false,
      this.sending = false,
      this.replyController,
      this.onReply,
      this.onPrevious,
      this.onNext,
      this.onReplied,
      this.onPauseChanged,
      this.ownerActions})
      : assert(!canReply || replyController != null),
        assert(progress.every((value) => value >= 0 && value <= 1)),
        progress = List.unmodifiable(progress);
  @override
  State<StoryViewerFrame> createState() => _StoryViewerFrameState();
}

class _StoryViewerFrameState extends State<StoryViewerFrame> {
  final _focus = FocusNode();
  bool _emoji = false, _held = false, _submitting = false;
  int _generation = 0;
  String? _error;
  bool get _busy => _submitting || widget.sending;
  bool get _enabled =>
      widget.available && widget.canReply && widget.onReply != null;
  @override
  void initState() {
    super.initState();
    _focus.addListener(_pause);
  }

  void _pause() => widget.onPauseChanged
      ?.call(!widget.available || _held || _focus.hasFocus || _emoji || _busy);
  @override
  void didUpdateWidget(covariant StoryViewerFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.identity != widget.identity ||
        !widget.available ||
        !widget.canReply) {
      _generation++;
      _emoji = _held = _submitting = false;
      _error = null;
      _focus.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pause();
      });
    }
  }

  Future<void> _send() async {
    if (!_enabled || _busy) return;
    final controller = widget.replyController!,
        body = widget.replyController!.text;
    if (body.trim().isEmpty || body.runes.length > 2000) return;
    final generation = _generation;
    setState(() {
      _submitting = true;
      _error = null;
    });
    _pause();
    try {
      final sent = await widget.onReply!(body);
      if (!mounted || generation != _generation || !widget.available) return;
      if (sent) {
        if (controller.text == body) controller.clear();
        _focus.unfocus();
        setState(() => _emoji = false);
        widget.onReplied?.call();
      } else {
        _error = 'Chưa gửi được phản hồi. Vui lòng thử lại.';
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        _error = 'Chưa gửi được phản hồi. Vui lòng thử lại.';
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _submitting = false);
        _pause();
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _focus.removeListener(_pause);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    return Scaffold(
        backgroundColor: colors.backgroundColor,
        body: SafeArea(
            child: Column(children: [
          if (widget.available && widget.progress.isNotEmpty)
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(children: [
                  for (var i = 0; i < widget.progress.length; i++)
                    Expanded(
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: LinearProgressIndicator(
                                value: widget.progress[i],
                                minHeight: 3,
                                color: colors.primaryColor,
                                backgroundColor: colors.borderColor)))
                ])),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(children: [
                if (widget.available) ...[
                  ProfileAvatar(
                      displayName: widget.displayName,
                      avatarId: widget.avatarUrl,
                      radius: 22),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(widget.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimaryColor)),
                        Text(widget.ageLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12,
                                color: colors.textSecondaryColor)),
                      ])),
                ] else
                  const Expanded(child: SizedBox()),
                if (widget.available && widget.ownerActions != null)
                  widget.ownerActions!,
                IconButton(
                    tooltip: 'Đóng tin',
                    onPressed: widget.onDismiss,
                    icon: const Icon(Icons.close)),
              ])),
          Expanded(
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: widget.available
                      ? LayoutBuilder(
                          builder: (context, constraints) => GestureDetector(
                              key: const ValueKey('story-media-gestures'),
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (details) => details.localPosition.dx <
                                      constraints.maxWidth / 2
                                  ? widget.onPrevious?.call()
                                  : widget.onNext?.call(),
                              onLongPressStart: (_) {
                                _held = true;
                                _pause();
                              },
                              onLongPressEnd: (_) {
                                _held = false;
                                _pause();
                              },
                              onLongPressCancel: () {
                                _held = false;
                                _pause();
                              },
                              onVerticalDragEnd: (details) {
                                if ((details.primaryVelocity ?? 0) > 300) {
                                  widget.onDismiss();
                                }
                              },
                              child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: SizedBox.expand(child: widget.media))))
                      : Center(
                          child: Text('Tin đã hết hạn hoặc không còn khả dụng',
                              key: const ValueKey('story-unavailable'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: colors.textSecondaryColor))))),
          if (widget.available && widget.canReply)
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                child: Column(children: [
                  if (_error != null)
                    Text(_error!,
                        style: TextStyle(color: colors.destructiveColor)),
                  ValueListenableBuilder<TextEditingValue>(
                      valueListenable: widget.replyController!,
                      builder: (context, value, _) => Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                    child: TextField(
                                        key:
                                            const ValueKey('story-reply-input'),
                                        controller: widget.replyController,
                                        focusNode: _focus,
                                        enabled: _enabled,
                                        minLines: 1,
                                        maxLines: 3,
                                        textCapitalization:
                                            TextCapitalization.sentences,
                                        onTap: () {
                                          if (_emoji) {
                                            setState(() => _emoji = false);
                                            _pause();
                                          }
                                        },
                                        decoration: InputDecoration(
                                            hintText: 'Trả lời tin...',
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 16,
                                                    vertical: 14),
                                            border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(28),
                                                borderSide: BorderSide(
                                                    color: colors
                                                        .inputBorderColor)),
                                            suffixIcon: IconButton(
                                                key: const ValueKey(
                                                    'story-reply-emoji'),
                                                tooltip: _emoji
                                                    ? 'Mở bàn phím'
                                                    : 'Chọn emoji',
                                                onPressed: !_enabled
                                                    ? null
                                                    : () {
                                                        setState(() =>
                                                            _emoji = !_emoji);
                                                        if (_emoji) {
                                                          _focus.unfocus();
                                                        } else {
                                                          _focus.requestFocus();
                                                        }
                                                        _pause();
                                                      },
                                                color: colors.primaryColor,
                                                icon: Icon(_emoji
                                                    ? Icons.keyboard
                                                    : Icons
                                                        .sentiment_satisfied_alt))))),
                                const SizedBox(width: 6),
                                IconButton.filled(
                                    key: const ValueKey('story-reply-send'),
                                    tooltip: 'Gửi phản hồi tin',
                                    style: IconButton.styleFrom(
                                        backgroundColor:
                                            CommunityTheme.brandBlue,
                                        foregroundColor: CommunityTheme.onBrand,
                                        disabledBackgroundColor:
                                            colors.borderColor),
                                    onPressed: _enabled &&
                                            !_busy &&
                                            value.text.trim().isNotEmpty &&
                                            value.text.runes.length <= 2000
                                        ? _send
                                        : null,
                                    icon: _busy
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: CommunityTheme.onBrand))
                                        : const Icon(Icons.send_rounded)),
                              ])),
                ])),
          if (widget.available &&
              widget.canReply &&
              _emoji &&
              MediaQuery.viewInsetsOf(context).bottom == 0)
            UnicodeEmojiPicker(textController: widget.replyController!),
        ])));
  }
}
