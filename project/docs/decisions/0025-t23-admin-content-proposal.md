# T23 — hợp đồng quản trị bài viết/bình luận đã duyệt

Trạng thái: **ĐÃ DUYỆT ngày 17/11/2026**: “Duyệt API/policy, mutation chỉ H2”. T23 §0.6 và §5 yêu cầu duyệt trước endpoint/hợp đồng mới; không mở rộng API tác giả thành quyền ADMIN ngầm.

Baseline: `GET /api/v1/posts?page&size` chỉ feed PUBLISHED theo block policy; `GET /api/v1/posts/{id}` chỉ bài published/khả dụng; `GET /api/v1/posts/{postId}/comments` trả List<CommentResponseDto>, không global paging/search. DELETE bài/bình luận chỉ cho tác giả, không có ADMIN override. `/api/v1/admin/**` đã có security matcher ADMIN.

Đề xuất nhỏ nhất đáp ứng T23, **không schema/Flyway, không sửa API mobile**:

| Route | Hợp đồng |
|---|---|
| GET `/api/v1/admin/posts` | `page=0`, `size=10` (1–100), `q` tối đa 120 ký tự tìm text hoặc displayName tác giả, `visibility` tùy chọn PUBLISHED/HIDDEN/DELETED; Spring Page<PostResponseDto> đầy đủ metadata. Sắp createdAt DESC, id DESC. |
| GET `/api/v1/admin/posts/{id}` | PostResponseDto hiện có, gồm visibility, legacy imageUrl, media D6A có thứ tự; có thể đọc nội dung đã hidden/deleted để quản trị. Không trả entity/secret. |
| GET `/api/v1/admin/comments` | `page/size/q/visibility` như trên, `postId` tùy chọn; Spring Page<AdminCommentDto>. q tìm text hoặc displayName. DTO: id, postId, authorId, authorDisplayName, authorAvatarId, text, parentCommentId, visibility, createdAt. Chi tiết dùng DTO này; context bài qua GET admin post thực. |
| DELETE `/api/v1/admin/posts/{id}` | 204 sau soft-delete (visibility=DELETED, deletedAt); lặp trên bản đã xóa trả 204. Không xóa rows/likes/comments/media/uploads; không restore/hide mới. |
| DELETE `/api/v1/admin/posts/{postId}/comments/{commentId}` | 204 sau soft-delete bình luận và reply trực tiếp đang còn hiển thị, cùng phạm vi xóa bình luận tác giả hiện có; lặp bản đã xóa trả 204; kiểm tra comment thuộc đúng post trước mutation. Không xóa vật lý hoặc media. |

Tất cả 5 endpoint: security matcher hiện có + kiểm tra ADMIN tại service. USER/anonymous bị từ chối ngay cả khi gọi URL trực tiếp. Chỉ nhánh ADMIN mới được đọc toàn bộ trạng thái/bỏ lọc block cá nhân; API USER/mobile không đổi. Không role escalation, report review, auto-ban, AI, bulk delete hay T24.

Input sai: 400; ID không tồn tại: 404; quyền sai: 403 theo chuẩn admin hiện có. q được trim; ký tự LIKE (%/_) xử lý như ký tự tìm literal, không thành wildcard người dùng tự mở rộng. Query paging tại DB, không lọc một page rồi coi là tìm toàn hệ thống. Page size giới hạn và join-fetch/batch media để tránh nạp toàn bộ dữ liệu.

Kiểm thử mutation **chỉ H2**, bao gồm ADMIN/USER/anonymous, page/search/filter/count, missing/mismatched target, escaped content, soft-delete/idempotency, không cascade/xóa upload, legacy/multiple media. MySQL dev chỉ GET và mở/hủy confirmation; không DELETE tài khoản/nội dung thật. Không cần migrate.

File dự kiến: controller/service/repository trong posts/comments, AdminCommentDto mới, tests H2 và OpenAPI sau duyệt; frontend features/posts, features/comments, component content dùng chung, thêm 2 routes/nav link vào shell T22. Giữ toàn bộ code T22, dependency và DB hiện tại.
