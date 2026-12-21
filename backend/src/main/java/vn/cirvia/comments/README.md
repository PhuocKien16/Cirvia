# comments
T31 adds viewer context and batched reactionSummary through the public Likes summary service. Published
third-party thread/history visibility stays as established by T11/T14; a comment/root whose author is blocked
or inactive receives no reaction summary, while new reaction endpoints deny that target. Post access is checked
before returning the thread. Root/reply authors are fetched in batches; no query per comment for reactions.
Create/reply/delete and moderation triggers remain; no comment-edit endpoint is introduced. See ADR 0039.
Module nghiệp vụ. Thêm controller, dto, service, entity, repository khi triển khai chức năng cụ thể; không sinh class rỗng chỉ để đủ cây. Service module khác là ranh giới truy cập. Kiểm tra quyền phía server. Test đặt cùng package dưới src/test/java.
