# 0021 — D5: một Post Detail chứa bình luận

Ngày: 16/11/2026. Quyết định theo prompt D5 revised đã được người dùng giao.

`PostDetailScreen` dùng PostCard D1 và `InlinePostDiscussion`, một vùng cuộn cho bài viết/bình luận và một composer cố định. AppBar lấy tên tác giả từ PostModel/detail API, hai khoảng leading/actions bằng nhau để tiêu đề căn giữa màn hình. Đã lưu tiếp tục là tab riêng tư có sẵn trong My Profile.

D5 §4 yêu cầu thay luồng navigation: Feed và cả hai loại Profile chuyển comment tap sang `/post-detail` với presentation arguments `(post, showComments)`. Route vẫn nhận PostModel cũ; `/comments` là alias tương thích vào cùng Post Detail với anchor bình luận. Xóa CommentsScreen cũ cùng composer trùng. Đây là thay đổi router tối thiểu được D5 giao rõ, không đổi route guard hoặc auth.

API GET `/posts/{id}/comments` hiện trả danh sách đầy đủ gồm `parentCommentId`; POST cùng path nhận parent ID; server kiểm tra quyền/block trên target rồi gom reply-to-reply về một cấp. UI nhóm response trong bộ nhớ, giữ tập thread mở, tính số reply từ bản ghi thật; không có N+1 hoặc API mới. Khi trả lời một reply, client vẫn gửi ID reply được chọn để server giữ kiểm tra block đúng người. Không có API comment-like nên không hiển thị nút thích bình luận giả. Share giữ hành vi thông báo chưa hỗ trợ của D1.

Không cần D5A cho replies hiện có. Nếu cần phân trang/lazy loading từng thread sau này, đó là thay đổi hợp đồng backend riêng; D5 không tạo endpoint, model, schema hay migration. Controller/repository/JWT/phân quyền hiện có giữ nguyên. Kiểm tra Flutter và bằng chứng Android được ghi tại `project/docs/reports/d5-saved-unified-post-detail.md`.
