import 'package:flutter/material.dart';
import '../theme/community_theme.dart';
import 'emoji_editing.dart';

/// Unicode keyboard UI, independent of application data and message transport.
class UnicodeEmojiPicker extends StatefulWidget {
  final TextEditingController textController;
  const UnicodeEmojiPicker({super.key, required this.textController});
  static void insert(TextEditingController controller, String value) =>
      EmojiEditing.insert(controller, value);

  @override
  State<UnicodeEmojiPicker> createState() => _UnicodeEmojiPickerState();
}

class _UnicodeEmojiPickerState extends State<UnicodeEmojiPicker> {
  int _tab = 1;
  final _recent = <String>[];
  static const _groups = [
    <String>[],
    [
      '😀',
      '😊',
      '🥰',
      '😍',
      '🤩',
      '😘',
      '😋',
      '😎',
      '🥳',
      '🤗',
      '🤔',
      '😅',
      '😭',
      '😮',
      '😡',
      '🤣',
      '😂',
      '😴',
      '👋',
      '👍',
      '👏',
      '🙌',
      '🙏',
      '💪',
      '👩🏽‍💻',
      '👨‍👩‍👧‍👦',
      '🇻🇳'
    ],
    ['☕', '🍵', '🧋', '🍕', '🍔', '🍰', '🍎', '🍓', '🥑', '🍜', '🍿', '🥤'],
    ['⚽', '🏀', '🎮', '🎵', '🎉', '✨', '🔥', '💯', '🚀', '🌟', '🎁', '🏆'],
    ['❤️', '🧡', '💛', '💚', '💙', '💜', '💕', '💖', '💔', '🌷', '🌻', '🌈']
  ];
  void _backspace() => EmojiEditing.backspace(widget.textController);

  @override
  Widget build(BuildContext context) {
    final emojis = _tab == 0 ? _recent : _groups[_tab];
    return Container(
        height: 228,
        color: CommunityTheme.of(context).surfaceColor,
        child: Column(children: [
          Row(children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                  child: IconButton(
                      tooltip: [
                        'Gần đây',
                        'Biểu cảm',
                        'Đồ ăn',
                        'Hoạt động',
                        'Yêu thích'
                      ][i],
                      onPressed: () => setState(() => _tab = i),
                      color: _tab == i
                          ? CommunityTheme.of(context).primaryColor
                          : CommunityTheme.of(context).textSecondaryColor,
                      icon: Icon(
                          [
                            Icons.history,
                            Icons.sentiment_satisfied_alt,
                            Icons.local_cafe_outlined,
                            Icons.sports_soccer,
                            Icons.favorite_border
                          ][i],
                          size: 20))),
            IconButton(
                tooltip: 'Xóa emoji',
                onPressed: _backspace,
                icon: const Icon(Icons.backspace_outlined, size: 20)),
          ]),
          Expanded(
              child: emojis.isEmpty
                  ? const Center(
                      child: Text('Emoji bạn sử dụng sẽ xuất hiện ở đây.'))
                  : GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 44, mainAxisExtent: 40),
                      itemCount: emojis.length,
                      itemBuilder: (context, index) {
                        final emoji = emojis[index];
                        return InkWell(
                            onTap: () {
                              UnicodeEmojiPicker.insert(
                                  widget.textController, emoji);
                              setState(() {
                                _recent.remove(emoji);
                                _recent.insert(0, emoji);
                                if (_recent.length > 24) _recent.removeLast();
                              });
                            },
                            child: Center(
                                child: Text(emoji,
                                    style: const TextStyle(fontSize: 24))));
                      })),
        ]));
  }
}
