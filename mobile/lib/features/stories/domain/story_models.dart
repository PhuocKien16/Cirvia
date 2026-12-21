import 'dart:io';

class StoryAuthor {
  final int userId;
  final String displayName;
  final String? avatarUrl;
  const StoryAuthor(this.userId, this.displayName, this.avatarUrl);
}

class StoryMedia {
  final bool video;
  final String mimeType;
  final int sizeBytes, width, height;
  final int? durationMs;
  final String? contentPath;
  const StoryMedia(this.video, this.mimeType, this.sizeBytes, this.width,
      this.height, this.durationMs, this.contentPath);
}

class StoryDetail {
  final int id;
  final StoryAuthor author;
  final String? caption;
  final DateTime createdAt, expiresAt, serverNow;
  final bool seen;
  final int? seenCount;
  final StoryMedia media;
  const StoryDetail(this.id, this.author, this.caption, this.createdAt,
      this.expiresAt, this.serverNow, this.seen, this.seenCount, this.media);
}

class StoryRef {
  final int id;
  final DateTime expiresAt;
  final bool seen;
  const StoryRef(this.id, this.expiresAt, this.seen);
}

class StoryGroup {
  final StoryAuthor author;
  final List<StoryRef> stories;
  StoryGroup(this.author, Iterable<StoryRef> stories)
      : stories = List.unmodifiable(stories);
  bool get unseen => stories.any((s) => !s.seen);
}

class StoryFeed {
  final DateTime serverNow;
  final StoryGroup own;
  final List<StoryGroup> items;
  final String? nextCursor;
  const StoryFeed(this.serverNow, this.own, this.items, this.nextCursor);
}

class StoryUpload {
  final int id;
  final String status;
  const StoryUpload(this.id, this.status);
}

class StoryReplyPreview {
  final int messageId;
  final int? storyId;
  final StoryDetail? story;
  const StoryReplyPreview(this.messageId, this.storyId, this.story);
}

class StoryViewerArgs {
  final List<int> ids;
  final int initialIndex;
  StoryViewerArgs(Iterable<int> ids, {this.initialIndex = 0})
      : ids = List.unmodifiable(ids);
}

class StoryDraft {
  final File file;
  final bool video, owned;
  final String mimeType;
  final int sizeBytes;
  const StoryDraft(this.file, this.video, this.mimeType, this.sizeBytes,
      {this.owned = false});
}
