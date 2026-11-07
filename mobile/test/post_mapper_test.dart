import 'package:flutter_test/flutter_test.dart';
import 'package:cirvia_mobile/features/posts/data/dto/post_dto.dart';
import 'package:cirvia_mobile/features/posts/data/mappers/post_mapper.dart';
import 'package:cirvia_mobile/features/posts/domain/models/post_model.dart';

void main() {
  group('PostMapper Tests', () {
    test('maps PostDto correctly to PostModel', () {
      final dto = PostDto(
        id: 101,
        authorId: 1,
        authorDisplayName: 'Minh Thư',
        authorEmail: 'minhthu@cirvia.vn',
        text: 'Chiều hoàng hôn bên bờ biển Mỹ Khê thật bình yên.',
        imageUrl: 'http://example.com/beach.jpg',
        locationName: 'Bãi biển Mỹ Khê',
        likeCount: 142,
        commentCount: 28,
        isLiked: true,
        createdAt: '2026-11-04T10:00:00Z',
      );

      final model = PostMapper.toDomain(dto);

      expect(model.id, 101);
      expect(model.authorDisplayName, 'Minh Thư');
      expect(model.authorEmail, 'minhthu@cirvia.vn');
      expect(model.text, 'Chiều hoàng hôn bên bờ biển Mỹ Khê thật bình yên.');
      expect(model.imageUrl, 'http://example.com/beach.jpg');
      expect(model.locationName, 'Bãi biển Mỹ Khê');
      expect(model.likeCount, 142);
      expect(model.commentCount, 28);
      expect(model.isLiked, true);
      expect(model.createdAt?.toUtc().year, 2026);
    });

    test('copyWith works properly on PostModel', () {
      final post = PostModel(
        id: 1,
        authorId: 1,
        authorDisplayName: 'Author',
        authorEmail: 'author@cirvia.vn',
        text: 'Hello',
        likeCount: 5,
        commentCount: 2,
        isLiked: false,
        createdAt: DateTime.now(),
      );

      final updated = post.copyWith(isLiked: true, likeCount: 6);
      expect(updated.isLiked, true);
      expect(updated.likeCount, 6);
      expect(updated.text, 'Hello');
      expect(post.isLiked, false); // immutability check
    });
  });
}
