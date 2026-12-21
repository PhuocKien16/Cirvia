import 'dart:io';

enum VoicePermission { granted, denied, permanentlyDenied }

class VoiceClip {
  final File file;
  final int durationMs, sizeBytes;
  const VoiceClip(this.file, this.durationMs, this.sizeBytes);
}

class VoiceCaptureFailure implements Exception {
  final String message;
  const VoiceCaptureFailure(this.message);
}

abstract class VoiceRecorder {
  Stream<VoiceClip> get completed;
  Future<VoicePermission> requestPermission();
  Future<File> start();
  Future<VoiceClip> stop();
  Future<void> cancel();
  Future<void> delete(File file);
  Future<void> openSettings();
}
