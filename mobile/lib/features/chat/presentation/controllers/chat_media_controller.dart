import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../../domain/models/chat_models.dart';
import '../../domain/repositories/chat_media_repository.dart';
import 'chat_inbox_controller.dart';
import 'chat_conversation_controller.dart';

enum ChatMediaPhase { selected, uploading, sending, failed, cancelled }

class ChatMediaDraft {
  final File file;
  final ChatMessageType type;
  final String mimeType,
      clientUploadId = newChatId(),
      clientMessageId = newChatId();
  final int sizeBytes;
  String? checksum, caption, error;
  int? attachmentId;
  double progress = 0;
  ChatMediaPhase phase = ChatMediaPhase.selected;
  Completer<void> cancellation = Completer<void>();
  ChatMediaDraft(this.file, this.type, this.mimeType, this.sizeBytes);
  bool get busy =>
      phase == ChatMediaPhase.uploading || phase == ChatMediaPhase.sending;
}

class ChatMediaController extends ChangeNotifier {
  final ChatConversationController conversation;
  final ChatMediaRepository repository;
  final ImagePicker picker;
  final drafts = <ChatMediaDraft>[];
  Iterable<ChatMediaDraft> get galleryDrafts =>
      drafts.where((d) => d.type != ChatMessageType.audio);
  final Map<int, Future<Uint8List>> _images = {};
  bool picking = false, sending = false, _disposed = false;
  String? error;
  int _epoch = 0;
  bool playbackActive = true;
  final Set<Future<void> Function()> _audioPausers = {};
  void registerAudio(Future<void> Function() pause) => _audioPausers.add(pause);
  void unregisterAudio(Future<void> Function() pause) =>
      _audioPausers.remove(pause);
  Future<void> pauseAudio({Future<void> Function()? except}) async {
    for (final pause in _audioPausers.toList()) {
      if (pause != except) await pause();
    }
  }

  void setPlaybackActive(bool active) {
    if (playbackActive == active) return;
    playbackActive = active;
    if (!active) unawaited(pauseAudio());
    if (!_disposed) notifyListeners();
  }

  Future<bool> sendVoice(ChatMediaDraft draft) async {
    if (sending ||
        draft.busy ||
        draft.type != ChatMessageType.audio ||
        conversation.conversation?.canSend != true) {
      return false;
    }
    if (!drafts.contains(draft)) drafts.add(draft);
    final epoch = _epoch;
    sending = true;
    notifyListeners();
    await _send(draft);
    if (_current(epoch)) {
      sending = false;
      notifyListeners();
    }
    return _current(epoch) &&
        conversation.messages.any((message) =>
            message.clientMessageId == draft.clientMessageId &&
            message.senderId == conversation.viewerId);
  }

  ChatMediaController(this.conversation, this.repository, {ImagePicker? picker})
      : picker = picker ?? ImagePicker() {
    conversation.inbox.addSessionEndListener(clear);
    conversation.addListener(_reconcile);
  }
  void _reconcile() {
    final keys = conversation.messages
        .where((m) => m.senderId == conversation.viewerId)
        .map((m) => m.clientMessageId)
        .toSet();
    final before = drafts.length;
    drafts.removeWhere((draft) => keys.contains(draft.clientMessageId));
    if (before != drafts.length && !_disposed) notifyListeners();
  }

  bool _current(int epoch) =>
      !_disposed && epoch == _epoch && conversation.inbox.userId != null;
  Future<void> pick({required bool video}) async {
    if (picking || sending || conversation.conversation?.canSend != true) {
      return;
    }
    final epoch = _epoch;
    picking = true;
    error = null;
    notifyListeners();
    try {
      final List<XFile> files;
      if (video) {
        final file = await picker.pickVideo(source: ImageSource.gallery);
        files = file == null ? [] : [file];
      } else {
        files = await picker.pickMultiImage();
      }
      if (!_current(epoch)) return;
      for (final file in files) {
        if (drafts.length >= 10) {
          error =
              'Mỗi lượt chọn tối đa 10 tệp. Mỗi tệp được gửi thành một tin nhắn riêng.';
          break;
        }
        final draft = await inspect(File(file.path), video: video);
        if (!_current(epoch)) return;
        drafts.add(draft);
      }
    } catch (e) {
      if (_current(epoch)) {
        error = e is ChatMediaValidation
            ? e.message
            : 'Không thể chọn tệp. Hãy kiểm tra quyền thư viện và thử lại.';
      }
    } finally {
      if (_current(epoch)) {
        picking = false;
        notifyListeners();
      }
    }
  }

  static Future<ChatMediaDraft> inspect(File file,
      {required bool video}) async {
    final length = await file.length(), limit = (video ? 50 : 5) * 1024 * 1024;
    if (length < 1 || length > limit) {
      throw ChatMediaValidation(
          video ? 'Video tối đa 50 MiB.' : 'Ảnh tối đa 5 MiB.');
    }
    final handle = await file.open();
    late Uint8List head;
    try {
      head = await handle.read(16);
    } finally {
      await handle.close();
    }
    final String mime;
    if (video &&
        head.length >= 12 &&
        String.fromCharCodes(head.sublist(4, 8)) == 'ftyp') {
      mime = 'video/mp4';
    } else if (!video &&
        head.length >= 3 &&
        head[0] == 255 &&
        head[1] == 216 &&
        head[2] == 255) {
      mime = 'image/jpeg';
    } else if (!video &&
        head.length >= 8 &&
        listEquals(head.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10])) {
      mime = 'image/png';
    } else if (!video &&
        head.length >= 12 &&
        String.fromCharCodes(head.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(head.sublist(8, 12)) == 'WEBP') {
      mime = 'image/webp';
    } else {
      throw ChatMediaValidation(video
          ? 'Chỉ hỗ trợ MP4 H.264/AAC, tối đa 120 giây và 1080p.'
          : 'Chỉ hỗ trợ ảnh JPG, PNG hoặc WebP.');
    }
    return ChatMediaDraft(file,
        video ? ChatMessageType.video : ChatMessageType.image, mime, length);
  }

  Future<Uint8List> image(ChatAttachment attachment) {
    final epoch = _epoch;
    if (!_images.containsKey(attachment.id) && _images.length >= 8) {
      _images.remove(_images.keys.first);
    }
    return _images.putIfAbsent(attachment.id, () async {
      try {
        final bytes = await repository.image(conversation.id, attachment);
        if (!_current(epoch)) {
          throw const ChatMediaValidation('Phiên đã thay đổi.');
        }
        return bytes;
      } catch (_) {
        _images.remove(attachment.id);
        rethrow;
      }
    });
  }

  void cancel(ChatMediaDraft draft) {
    if (draft.phase == ChatMediaPhase.sending) return;
    if (!draft.cancellation.isCompleted) draft.cancellation.complete();
    draft.phase = ChatMediaPhase.cancelled;
    drafts.remove(draft);
    notifyListeners();
  }

  Future<bool> sendQueued(String caption) async {
    if (sending ||
        drafts.isEmpty ||
        conversation.conversation?.canSend != true ||
        caption.runes.length > 2000) {
      return false;
    }
    final selected = drafts
        .where((d) =>
            d.phase == ChatMediaPhase.selected &&
            d.type != ChatMessageType.audio)
        .toList();
    if (selected.isEmpty) return false;
    selected.first.caption = caption.isEmpty ? null : caption;
    final epoch = _epoch;
    sending = true;
    notifyListeners();
    for (final draft in selected) {
      if (!_current(epoch)) break;
      if (drafts.contains(draft)) await _send(draft);
    }
    if (_current(epoch)) {
      sending = false;
      notifyListeners();
    }
    return true;
  }

  Future<void> retry(ChatMediaDraft draft) async {
    if (sending || draft.busy || !drafts.contains(draft)) return;
    final epoch = _epoch;
    sending = true;
    notifyListeners();
    await _send(draft);
    if (_current(epoch)) {
      sending = false;
      notifyListeners();
    }
  }

  Future<void> _send(ChatMediaDraft draft) async {
    if (conversation.conversation?.canSend != true) return;
    final epoch = _epoch;
    draft.cancellation = Completer<void>();
    draft.phase = ChatMediaPhase.uploading;
    draft.error = null;
    notifyListeners();
    bool cancelled() =>
        !_current(epoch) ||
        draft.cancellation.isCompleted ||
        !drafts.contains(draft);
    try {
      final checksum =
          (await sha256.bind(draft.file.openRead()).first).toString();
      if (cancelled()) return;
      if (await draft.file.length() != draft.sizeBytes ||
          (draft.checksum != null && draft.checksum != checksum)) {
        throw const ChatMediaValidation('Tệp đã thay đổi. Hãy chọn lại tệp.');
      }
      draft.checksum = checksum;
      final reservation = draft.attachmentId == null
          ? await repository.reserve(conversation.id,
              clientUploadId: draft.clientUploadId,
              type: draft.type,
              mimeType: draft.mimeType,
              sizeBytes: draft.sizeBytes)
          : await repository.metadata(conversation.id, draft.attachmentId!);
      if (cancelled()) return;
      draft.attachmentId = reservation.id;
      if (reservation.status == 'EXPIRED') {
        throw const ChatMediaValidation(
            'Tệp đính kèm đã hết hạn. Hãy chọn lại tệp.');
      }
      if (reservation.status != 'READY' && reservation.status != 'ATTACHED') {
        final ready = await repository.upload(
            conversation.id, draft.attachmentId!, draft.file,
            mimeType: draft.mimeType,
            sha256: checksum,
            sizeBytes: draft.sizeBytes,
            cancelled: draft.cancellation.future, onProgress: (sent, total) {
          if (!cancelled()) {
            draft.progress = (sent / total).clamp(0, 1);
            notifyListeners();
          }
        });
        if (cancelled()) return;
        if (ready.status != 'READY' && ready.status != 'ATTACHED') {
          throw const ChatMediaValidation(
              'Máy chủ chưa xác nhận tệp đã sẵn sàng.');
        }
      }
      if (cancelled()) return;
      draft.progress = 1;
      draft.phase = ChatMediaPhase.sending;
      notifyListeners();
      final message = await conversation.inbox.repository.send(conversation.id,
          clientMessageId: draft.clientMessageId,
          type: draft.type,
          body: draft.caption,
          attachmentId: draft.attachmentId);
      if (!_current(epoch)) return;
      conversation.receivePersisted(message);
      drafts.remove(draft);
      unawaited(conversation.inbox.refreshConversation(conversation.id));
    } catch (e) {
      if (!cancelled()) {
        draft.phase = ChatMediaPhase.failed;
        draft.error = e is ChatMediaValidation ? e.message : chatError(e);
      }
    } finally {
      if (_current(epoch)) notifyListeners();
    }
  }

  void clear() {
    _epoch++;
    for (final draft in drafts) {
      if (!draft.cancellation.isCompleted) draft.cancellation.complete();
    }
    drafts.clear();
    _images.clear();
    error = null;
    picking = sending = false;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    clear();
    conversation.removeListener(_reconcile);
    conversation.inbox.removeSessionEndListener(clear);
    super.dispose();
  }
}

class ChatMediaValidation implements Exception {
  final String message;
  const ChatMediaValidation(this.message);
  @override
  String toString() => message;
}
