# Comments — T23

Route `/comments` dùng shell/guard T22. GET `/api/v1/admin/comments` là global paging thực, với `page/size/q/visibility/postId`; không gom từng page feed để giả danh sách toàn hệ thống. Query nằm trong URL; xem bình luận một bài qua `/comments?postId=ID`.

Chi tiết có full text escaped, tác giả, trạng thái thật, createdAt, postId, parentCommentId; mở context qua PostDetailDialog và GET admin post thực. Không suy diễn API nested thread mới.

DELETE admin `/posts/{postId}/comments/{commentId}` theo policy đã duyệt: soft-delete target và reply trực tiếp đang published, kiểm tra đúng post, không xóa vật lý. Confirmation giải thích phạm vi; không success optimistic hoặc bulk action. Trạng thái DELETED không gửi lại; thiếu OpenAPI DELETE thì action unavailable rõ ràng.

Dùng chung các component/state T23 với Posts. Mutation chỉ test H2. Xem [ADR 0025](../../../../project/docs/decisions/0025-t23-admin-content-proposal.md) và [báo cáo](../../../../project/docs/reports/t23-web-admin-posts-comments.md).
