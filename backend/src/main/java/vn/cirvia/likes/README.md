# likes
T31 extends this module to the seven canonical ReactionType values, using the approved V15.
ReactionService owns atomic set/switch/remove and the legacy adapters; ReactionRepository uses bound JDBC
parameters, existing PK uniqueness and grouped batches of at most 250 target IDs. Post/Comment public access
services enforce current target/root/account/block access without a circular dependency on content services.
New summaries return totalCount/counts/myReaction and LIKE-only likeCount/isLiked. Legacy POST/DELETE /like
remain compatible: POST sets LIKE, DELETE removes LIKE only; unavailable legacy cleanup returns zero count.
No reaction notifications or moderation jobs are created. Schema and tests: ADR 0039 and the T31 report.
T31.6 /reactions/users reads Post/Comment reactors with pagination/type filters and a flat public projection
(userId/displayName/avatarUrl/reactionType). Target/root access is checked before data reads. ACTIVE and
bidirectional block filtering precedes counts/paging; visibleSummary is separate from unchanged T31 totals.
Count and rows use one repeatable-read snapshot, userId ASC, private/no-store. Reuses V15; no migration.
Module nghiệp vụ. Thêm controller, dto, service, entity, repository khi triển khai chức năng cụ thể; không sinh class rỗng chỉ để đủ cây. Service module khác là ranh giới truy cập. Kiểm tra quyền phía server. Test đặt cùng package dưới src/test/java.
