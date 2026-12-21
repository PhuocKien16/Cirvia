import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:image_picker/image_picker.dart';
import '../domain/story_models.dart';
import '../domain/story_repository.dart';

class StoryGallery implements StoryPicker {
  final ImagePicker picker;
  final Set<String> _owned = {};
  StoryGallery({ImagePicker? picker}) : picker = picker ?? ImagePicker();
  @override
  Future<StoryDraft?> pick({required bool video, bool camera = false}) async {
    final source = camera ? ImageSource.camera : ImageSource.gallery;
    final chosen = video
        ? await picker.pickVideo(
            source: source, maxDuration: const Duration(seconds: 15))
        : await picker.pickImage(source: source);
    if (chosen == null) return null;
    final file = File(chosen.path),
        name = chosen.name.toLowerCase(),
        size = await File(chosen.path).length();
    final mime = video
        ? 'video/mp4'
        : name.endsWith('.png')
            ? 'image/png'
            : name.endsWith('.webp')
                ? 'image/webp'
                : (name.endsWith('.jpg') || name.endsWith('.jpeg'))
                    ? 'image/jpeg'
                    : null;
    if (mime == null || size < 1 || size > (video ? 10485760 : 5242880)) {
      throw const FormatException('Unsupported Story selection');
    }
    return StoryDraft(file, video, mime, size);
  }

  @override
  Future<StoryDraft> crop(StoryDraft draft) async {
    if (draft.video) throw const FormatException('Photo crop only');
    final bytes = await draft.file.readAsBytes();
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    if (descriptor.width * descriptor.height > 20000000) {
      descriptor.dispose();
      buffer.dispose();
      throw const FormatException('Photo exceeds20MP');
    }
    final codec = await descriptor.instantiateCodec();
    final ui.Image image;
    try {
      image = (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
      descriptor.dispose();
      buffer.dispose();
    }
    try {
      final width = min(image.width.toDouble(), image.height * 4 / 5),
          height = width * 5 / 4;
      final outWidth = min(1080, width.round()),
          outHeight = (outWidth * 5 / 4).round();
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(
          image,
          ui.Rect.fromLTWH((image.width - width) / 2,
              (image.height - height) / 2, width, height),
          ui.Rect.fromLTWH(0, 0, outWidth.toDouble(), outHeight.toDouble()),
          ui.Paint());
      final picture = recorder.endRecording();
      final result = await picture.toImage(outWidth, outHeight);
      picture.dispose();
      try {
        final encoded = await result.toByteData(format: ui.ImageByteFormat.png);
        if (encoded == null || encoded.lengthInBytes > 5242880) {
          throw const FormatException('Cropped photo exceeds limit');
        }
        final directory =
            await Directory.systemTemp.createTemp('cirvia_story_');
        final file = File('${directory.path}/crop.png');
        await file.writeAsBytes(
            encoded.buffer
                .asUint8List(encoded.offsetInBytes, encoded.lengthInBytes),
            flush: true);
        _owned.add(file.absolute.path);
        return StoryDraft(file, false, 'image/png', encoded.lengthInBytes,
            owned: true);
      } finally {
        result.dispose();
      }
    } finally {
      image.dispose();
    }
  }

  @override
  Future<void> discard(StoryDraft draft) async {
    if (!draft.owned || !_owned.remove(draft.file.absolute.path)) return;
    try {
      await draft.file.delete();
      await draft.file.parent.delete();
    } catch (_) {/* private cache only */}
  }
}
