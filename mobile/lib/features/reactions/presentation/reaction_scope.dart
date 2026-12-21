import 'package:flutter/widgets.dart';
import 'reaction_controller.dart';

class ReactionScope extends InheritedNotifier<ReactionController> {
  const ReactionScope(
      {super.key, required ReactionController controller, required super.child})
      : super(notifier: controller);
  static ReactionController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReactionScope>()?.notifier;
}
