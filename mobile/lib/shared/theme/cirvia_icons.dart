import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Centralized Soft Modern rounded icon system for Cirvia.
/// Uses CupertinoIcons (soft rounded Regular & Fill variants) for full
/// compatibility with Flutter 3.47+ (`final class IconData`), since
/// `phosphor_flutter 2.1.0` fails to compile (`extends IconData`).
abstract final class CirviaIcons {
  // Navigation
  static const IconData home = CupertinoIcons.house;
  static const IconData homeFill = CupertinoIcons.house_fill;
  static const IconData discover = CupertinoIcons.compass;
  static const IconData discoverFill = CupertinoIcons.compass_fill;
  static const IconData messages = CupertinoIcons.chat_bubble;
  static const IconData messagesFill = CupertinoIcons.chat_bubble_fill;
  static const IconData profile = CupertinoIcons.person;
  static const IconData profileFill = CupertinoIcons.person_fill;
  static const IconData create = CupertinoIcons.plus;

  // Header & System
  static const IconData notification = CupertinoIcons.bell;
  static const IconData notificationFill = CupertinoIcons.bell_fill;
  static const IconData settings = CupertinoIcons.gear;
  static const IconData search = CupertinoIcons.search;
  static const IconData back = CupertinoIcons.arrow_left;
  static const IconData more = CupertinoIcons.ellipsis;
  static const IconData close = CupertinoIcons.xmark;
  static const IconData newMessage = CupertinoIcons.square_pencil;

  // Social & Profile
  static const IconData friends = CupertinoIcons.person_2;
  static const IconData friendRequest = CupertinoIcons.person_badge_plus;
  static const IconData editProfile = CupertinoIcons.pencil;
  static const IconData posts = CupertinoIcons.doc_text;
  static const IconData calendar = CupertinoIcons.calendar;
  static const IconData lock = Icons.lock_outline;

  // Post Interactions (Emoji reactions remain real emoji assets)
  static const IconData like = Icons.favorite_border;
  static const IconData likeFill = Icons.favorite;
  static const IconData thumbsUp = CupertinoIcons.hand_thumbsup;
  static const IconData thumbsUpFill = CupertinoIcons.hand_thumbsup_fill;
  static const IconData comment = CupertinoIcons.chat_bubble;
  static const IconData bookmark = CupertinoIcons.bookmark;
  static const IconData bookmarkFill = CupertinoIcons.bookmark_fill;
  static const IconData share = CupertinoIcons.arrowshape_turn_up_right;

  // Composer & Media
  static const IconData image = CupertinoIcons.photo;
  static const IconData camera = CupertinoIcons.camera;
  static const IconData video = CupertinoIcons.videocam;
  static const IconData microphone = CupertinoIcons.mic;
  static const IconData emoji = CupertinoIcons.smiley;
  static const IconData keyboard = CupertinoIcons.keyboard;
  static const IconData send = CupertinoIcons.paperplane_fill;
  static const IconData location = CupertinoIcons.location;
  static const IconData globe = CupertinoIcons.globe;

  // Status & Actions
  static const IconData check = Icons.check_rounded;
  static const IconData checks = Icons.done_all_rounded;
  static const IconData playFill = CupertinoIcons.play_fill;
  static const IconData pauseFill = CupertinoIcons.pause_fill;
  static const IconData trash = CupertinoIcons.trash;
  static const IconData copy = CupertinoIcons.doc_on_doc;
  static const IconData flag = CupertinoIcons.flag;
  static const IconData logout = CupertinoIcons.square_arrow_right;
  static const IconData appearance = CupertinoIcons.paintbrush;
  static const IconData security = CupertinoIcons.shield;
  static const IconData info = CupertinoIcons.info;
}
