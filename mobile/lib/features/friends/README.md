# friends — Task 10

Task 11: block giữ canonical row nhưng chuyển ACCEPTED sang REMOVED/PENDING sang CANCELED. Backend loại blocked pairs khỏi list/count; controller revision hiện có bỏ cache bạn và tải số liệu thật sau confirmed block, unblock không tự khôi phục bạn bè.

Danh sách/search/count bạn ACTIVE đã ACCEPTED và hủy kết bạn, dùng API thật. Domain không biết HTTP; data DTO/mapper/repository gọi ApiClient; controller quản lý debounce 400 ms, metadata, phân trang và count; widgets dùng AppTheme/ProfileAvatar/BottomNavBar hiện có.

FriendsController dùng mutation lock và relationship state của FriendRequestController để đồng bộ Profile/Requests, bỏ response cũ và clear cùng session. Count toàn bộ lấy totalFriends, độc lập số kết quả tìm kiếm/đã tải; Profile dùng GET size=1 khi cần count. Cache accepted chỉ merge khi read/mutation epoch của target không đổi. Không fetch theo build.

Hủy cần dialog và server-confirmed response, version của accepted row. Lỗi giữ dữ liệu; 409 reload state/list. Backend giữ REMOVED row, có thể gửi lại theo Task 09. Không mock runtime hoặc xây lại block/chat/notification. Hợp đồng trong OpenAPI, quyết định 0006, tests friends_management_test.dart và báo cáo Task 10.

Task 12A: hỗ trợ ownerId tùy chọn qua GET /users/{id}/friends được backend cấp quyền owner/ACCEPTED không block. Route owner khác tạo controller riêng và dispose cùng screen, dùng lại FriendsScreen/FriendCard nhưng không hủy kết bạn hoặc merge relationship của owner vào cache của viewer. Count/list reset khi thay đổi quan hệ/logout; 403/404 xóa dữ liệu cũ cả ở trang sau/count. Xem quyết định 0012 và friend_privacy_test.dart.
