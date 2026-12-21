# 0012 — Task 12A addendum: số lượng và danh sách bạn bè riêng tư

Ngày 13/11/2026. Nguồn yêu cầu: `project/prompts/MOBILE-UI.md` (nội dung Task 12A Friend Count & Friend List Privacy). Đây là thay đổi tích hợp/nghiệp vụ được giao, không phải task chỉ sửa style.

## Hợp đồng và quyền

- Giữ GET `/api/v1/friends` cho chính JWT principal. Thêm GET `/api/v1/users/{id}/friends?q=&page=&size=` với cùng `FriendsPageDto`, search literal/pagination database và public fields hiện có. Không tin viewerId/recipientId do client gửi.
- `FriendVisibilityService` dùng repository Friendship và BlockPolicyService: owner hoặc cặp ACCEPTED không block mới có quyền. Đặt service riêng để UserService lấy count mà không tạo vòng UserService ↔ FriendRequestService.
- Thêm optional `friendsCount` cho GET profile `/users/{id}`. Owner/accepted friend nhận số thật (kể cả 0). Người ngoài/PENDING/REJECTED/CANCELED/REMOVED không nhận field này; không thay bằng 0/null trong JSON. Profile blocked giữ 404.
- List không được phép trả 403 (hoặc 404 khi target bị block/không tồn tại), không có content/totalFriends. Giữ security entry point hiện có của `/users/**`: anonymous trả 403; không thay auth/rule để khớp kỳ vọng test. Mỗi request kể cả trang sau đều kiểm tra lại quyền.
- Count và list cùng lọc ACTIVE/ACCEPTED, block owner–item và viewer–item ở SQL (kể cả count query). `totalFriends` độc lập keyword, `totalElements` theo keyword. Ví dụ B kết bạn A/C nhưng A–C có block: A được xem B nhưng không thấy C; count/list của A cùng loại C, count của B vẫn giữ bạn bè B thực sự nhìn thấy. Không lộ count qua metadata pagination của rows bị lọc.
- Unfriend/block hiện có thu hồi access; unblock không khôi phục friendship. Không viết lại send/accept/reject/unfriend/block hoặc notification.

## Flutter

- Profile statistic Bạn bè dùng count server và mở `/friends`: own route không argument, public route truyền owner ID. Restricted hiển thị khóa + “Chỉ bạn bè”, không click/không số giả. DTO/model dùng nullable count để giữ khác biệt missing và zero.
- Dùng lại FriendsScreen/FriendCard, search/loading/error/retry/refresh/pagination. Route xem owner khác dùng controller riêng immutable ownerId, được tạo một lần cho route và dispose cùng screen; session clear bỏ response cũ. Route profile cũng giữ cùng controller qua các lần rebuild.
- Danh sách owner khác là read-only, không UnfriendMenu và không merge friends của owner vào relationship cache của viewer (tránh suy diễn bạn của B cũng là bạn của A). Tap item vẫn GET profile qua route hiện có, backend kiểm tra block như trước.
- Sau relationship revision, count/list cũ bị xóa và đọc lại server. 403/404 ở refresh, count hoặc load-more xóa toàn bộ rows/count cũ, vô hiệu response đang chạy. Public profile cũng bỏ count ngay khi local relationship thay đổi và tải lại theo quyền mới.
- Test màn Profile thật ở 360px phát hiện overflow có sẵn ở header/tab và BottomNavBar dùng chung với Friends/Profile. Chỉ thêm ràng buộc Flexible/Expanded và ellipsis cho label để vừa chiều rộng; không đổi theme, token, mục điều hướng hoặc hành vi. Không thêm Saved Posts.

## Phạm vi và kiểm chứng

Không schema/migration/dependency/lockfile/Web Admin/CI/rule/guard thay đổi; không reset MySQL hoặc sửa database chính. OpenAPI được cập nhật cùng endpoint và optional DTO. Test fixture chỉ trong test/target; production vẫn dùng API thật. Các dirty/untracked từ task trước được giữ nguyên.

Kết quả chạy, danh sách file và giới hạn thực tế: [báo cáo Task 12A](../reports/TASK-12A-FRIEND-PRIVACY-IMPLEMENTATION.md). REST không chủ động đẩy thay đổi từ user khác: backend từ chối request tiếp theo ngay sau commit; client cập nhật sau action/return/resume/manual refresh, không tuyên bố đồng bộ push khi app đóng.
