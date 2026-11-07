import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/comments/data/dto/comment_dto.dart';
import 'package:cirvia_mobile/features/comments/data/mappers/comment_mapper.dart';

void main() {
  group('CommentMapper Tests', () {
    test('maps CommentDto correctly to CommentModel', () {
      final dto = CommentDto(
        id: 55,
        postId: 101,
        authorId: 2,
        authorDisplayName: 'Quang Huy',
        authorAvatarId: 'avatar_1',
        text: 'Bãi biển Đà Nẵng mùa này đẹp thật sự chị ơi!',
        parentCommentId: null,
        isAuthor: false,
        createdAt: '2026-11-04T11:00:00Z',
      );

      final model = CommentMapper.toDomain(dto);

      expect(model.id, 55);
      expect(model.postId, 101);
      expect(model.authorId, 2);
      expect(model.authorDisplayName, 'Quang Huy');
      expect(model.authorAvatarId, 'avatar_1');
      expect(model.text, 'Bãi biển Đà Nẵng mùa này đẹp thật sự chị ơi!');
      expect(model.parentCommentId, isNull);
      expect(model.isAuthor, false);
      expect(model.createdAt?.toUtc().year, 2026);
    });
  });
}
