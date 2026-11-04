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
        authorName: 'Quang Huy',
        authorEmail: 'quanghuy@cirvia.vn',
        text: 'Bãi biển Đà Nẵng mùa này đẹp thật sự chị ơi!',
        isPostAuthor: false,
        likeCount: 8,
        createdAt: '2026-11-04T11:00:00Z',
      );

      final model = CommentMapper.toDomain(dto);

      expect(model.id, 55);
      expect(model.postId, 101);
      expect(model.authorId, 2);
      expect(model.authorName, 'Quang Huy');
      expect(model.text, 'Bãi biển Đà Nẵng mùa này đẹp thật sự chị ơi!');
      expect(model.isPostAuthor, false);
      expect(model.likeCount, 8);
      expect(model.createdAt.toUtc().year, 2026);
    });
  });
}

