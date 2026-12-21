import 'package:flutter/material.dart';
import '../../../../shared/widgets/unicode_emoji_picker.dart';
import '../../../../shared/widgets/emoji_editing.dart';

/// T29 compatibility wrapper over the shared Unicode keyboard.
class ChatEmojiPicker extends StatelessWidget {
  final TextEditingController textController;
  const ChatEmojiPicker({super.key, required this.textController});
  static void insert(TextEditingController controller, String value) =>
      EmojiEditing.insert(controller, value);
  @override
  Widget build(BuildContext context) =>
      UnicodeEmojiPicker(textController: textController);
}
