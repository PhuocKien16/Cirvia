import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Shares only the unread number; navigation remains independent of chat data.
class ChatUnreadScope extends InheritedNotifier<ValueListenable<int?>> {
  const ChatUnreadScope(
      {super.key, required ValueListenable<int?> unread, required super.child})
      : super(notifier: unread);
  static int? countOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ChatUnreadScope>()
      ?.notifier
      ?.value;
}
