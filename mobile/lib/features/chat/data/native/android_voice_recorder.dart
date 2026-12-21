import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import '../../domain/repositories/voice_recorder.dart';

/// Native Android AAC recorder. Each controller owns a private recording lease.
class AndroidVoiceRecorder implements VoiceRecorder {
  static const _channel = MethodChannel('vn.cirvia/voice_recorder');
  static final _events = StreamController<Map<String, dynamic>>.broadcast();
  static bool _installed = false;
  static int _sequence = 0;
  final _owner =
      'voice_${DateTime.now().microsecondsSinceEpoch}_${_sequence++}';
  AndroidVoiceRecorder() {
    if (!_installed) {
      _installed = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'completed' || call.method == 'failed') {
          _events.add({
            ...Map<String, dynamic>.from(call.arguments as Map),
            'event': call.method
          });
        }
      });
    }
  }
  @override
  Stream<VoiceClip> get completed =>
      _events.stream.where((event) => event['owner'] == _owner).map((event) {
        if (event['event'] == 'failed') {
          throw const VoiceCaptureFailure(
              'Không thể ghi âm. Vui lòng thử lại.');
        }
        return _clip(event);
      });
  VoiceClip _clip(dynamic value) {
    final data = Map<String, dynamic>.from(value as Map);
    final duration = data['durationMs'], bytes = data['sizeBytes'];
    if (data['path'] is! String ||
        duration is! int ||
        duration < 1 ||
        duration > 120000 ||
        bytes is! int ||
        bytes < 1 ||
        bytes > 10485760) {
      throw const VoiceCaptureFailure(
          'Bản ghi không hợp lệ hoặc vượt giới hạn.');
    }
    return VoiceClip(File(data['path'] as String), duration, bytes);
  }

  Future<T?> _call<T>(String method,
      [Map<String, dynamic> values = const {}]) async {
    try {
      return await _channel
          .invokeMethod<T>(method, {'owner': _owner, ...values});
    } on PlatformException {
      throw const VoiceCaptureFailure(
          'Không thể sử dụng micro. Vui lòng thử lại.');
    } on MissingPluginException {
      throw const VoiceCaptureFailure(
          'Thiết bị chưa hỗ trợ ghi âm trong phiên này.');
    }
  }

  @override
  Future<VoicePermission> requestPermission() async =>
      switch (await _call<String>('permission')) {
        'granted' => VoicePermission.granted,
        'permanentlyDenied' => VoicePermission.permanentlyDenied,
        _ => VoicePermission.denied,
      };
  @override
  Future<File> start() async => File((await _call<String>('start'))!);
  @override
  Future<VoiceClip> stop() async => _clip(await _call<Map>('stop'));
  @override
  Future<void> cancel() async {
    await _call<void>('cancel');
  }

  @override
  Future<void> delete(File file) async {
    await _call<void>('delete', {'path': file.path});
  }

  @override
  Future<void> openSettings() async {
    await _call<void>('settings');
  }
}
