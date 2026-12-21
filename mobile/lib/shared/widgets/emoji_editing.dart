import 'package:flutter/widgets.dart';

/// Emoji keyboard edits use UTF-16 offsets aligned to complete grapheme clusters.
abstract final class EmojiEditing {
  static List<int> _boundaries(String text) {
    final result = <int>[0];
    var offset = 0;
    for (final cluster in text.characters) {
      offset += cluster.length;
      result.add(offset);
    }
    return result;
  }

  static void insert(TextEditingController controller, String emoji) {
    final value = controller.value, selection = controller.selection;
    final boundaries = _boundaries(value.text);
    final rawStart = selection.isValid
        ? selection.start.clamp(0, value.text.length)
        : value.text.length;
    final rawEnd = selection.isValid
        ? selection.end.clamp(0, value.text.length)
        : value.text.length;
    int start, end;
    if (rawStart == rawEnd) {
      // A caret inside a surrogate/ZWJ cluster inserts AFTER the whole cluster.
      start = end = boundaries.firstWhere((v) => v >= rawStart);
    } else {
      start = boundaries.lastWhere((v) => v <= rawStart);
      end = boundaries.firstWhere((v) => v >= rawEnd);
    }
    _replace(controller, start, end, emoji);
  }

  static void backspace(TextEditingController controller) {
    final value = controller.value, selection = controller.selection;
    if (selection.isValid && !selection.isCollapsed) {
      insert(controller, '');
      return;
    }
    final caret = selection.isValid
        ? selection.start.clamp(0, value.text.length)
        : value.text.length;
    if (caret == 0) return;
    final boundaries = _boundaries(value.text),
        end = boundaries.firstWhere((v) => v >= caret);
    final start = boundaries.lastWhere((v) => v < end);
    _replace(controller, start, end, '');
  }

  static void _replace(
      TextEditingController controller, int start, int end, String inserted) {
    final old = controller.value,
        delta = inserted.length - (end - start),
        composing = old.composing;
    var nextComposing = TextRange.empty;
    if (composing.isValid &&
        !composing.isCollapsed &&
        composing.end <= old.text.length) {
      if (composing.end <= start) {
        nextComposing = composing;
      } else if (composing.start >= end) {
        nextComposing = TextRange(
            start: composing.start + delta, end: composing.end + delta);
      }
      // An overlapping edit commits only the current composing segment, retaining draft text.
    }
    controller.value = TextEditingValue(
        text: old.text.replaceRange(start, end, inserted),
        selection: TextSelection.collapsed(offset: start + inserted.length),
        composing: nextComposing);
  }
}
