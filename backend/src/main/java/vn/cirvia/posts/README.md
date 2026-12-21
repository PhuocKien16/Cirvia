# posts

D6A adds post_media and new-upload metadata via approved V12, retaining posts.image_url as the legacy cover. PostService/PostMediaService enforce ownership, 0–5 unique images, ordered transactional edits and batched response mapping. Public/Saved DTOs expose the same ordered media without author email. Existing Like/Comment/Bookmark/block behavior remains unchanged. See project/docs/decisions/0023-d6a-multiple-images-proposal.md.
Module nghiệp vụ. Thêm controller, dto, service, entity, repository khi triển khai chức năng cụ thể; không sinh class rỗng chỉ để đủ cây. Service module khác là ranh giới truy cập. Kiểm tra quyền phía server. Test đặt cùng package dưới src/test/java.

Task 14: SavedPostService owns private, idempotent POST/DELETE /posts/{id}/save.
Ordered User locks shared with blocking, followed by current Post/relation locks,
serialize duplicate writes and avoid stale MySQL REPEATABLE READ snapshots.
V9 adds saved_posts with unique(user_id,post_id), list index and RESTRICT FKs;
main application requires explicit approval. Never edit V1–V8 or cascade content.
GET /posts/saved filters publication, deleted_at, active author and both block
directions before database pagination/count; ordered saved created_at/id DESC.
Saved DTO uses PublicPostResponseDto, with no email/saver list/public counter.
Feed/detail/profile add viewer-only isSaved/canSave; batch saved/block queries
per page. Existing like/comment queries are unchanged.
User-approved Task 14 policy also removes blocked authors from feed and denies
detail in both directions (404); inaccessible saved references remain stored.
SavedPostIntegrationTest covers JWT isolation, duplicates/concurrency, revoked
content, sorting/pagination, block policy and one saved-state query per feed page.
