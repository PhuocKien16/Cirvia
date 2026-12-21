import 'package:flutter/material.dart';
import '../controllers/post_share_controller.dart';

class PostShareScope extends InheritedWidget {
  final PostShareController Function(int postId) create;
  const PostShareScope({super.key, required this.create, required super.child});
  static PostShareScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PostShareScope>();
  @override
  bool updateShouldNotify(PostShareScope oldWidget) =>
      create != oldWidget.create;
}
