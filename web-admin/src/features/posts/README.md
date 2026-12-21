# Posts — T23

Route `/posts`, layout/guard của T22. View → `usePosts`/`usePostDetail` → repository → shared HTTP client. Không HTTP trong component.

API đã được duyệt: GET `/api/v1/admin/posts` với `page/size/q/visibility`, GET detail theo ID, DELETE soft-delete. Tất cả ADMIN-only ở backend. Không dùng feed của USER làm danh sách quản trị. Query và trang được lưu trong URL; totals lấy từ Spring Page. Không có hide/restore hoặc role mutation.

Detail hỗ trợ legacy imageUrl và ordered D6A media; nội dung luôn text escaped, URL ảnh chỉ HTTP(S), ảnh lỗi có fallback. Tác giả hiển thị bằng UserAvatar; không tạo link user detail giả vì T22 hiện chỉ có dialog, chưa có route user-ID.

Dùng chung `ContentTable`, `ContentDeleteDialog`, `ContentStatus`, `ContentMedia`, `AdminLoadError` và content-list state với Comments. Xóa chỉ báo thành công sau 204, chặn submit trùng, reload page thực và quay về trang hợp lệ nếu cần; bỏ late response khi đổi phiên/query.

Xem [ADR 0025](../../../../project/docs/decisions/0025-t23-admin-content-proposal.md) và [báo cáo T23](../../../../project/docs/reports/t23-web-admin-posts-comments.md). Mutation nghiệm thu chỉ trên H2; không xóa nội dung MySQL chia sẻ.
