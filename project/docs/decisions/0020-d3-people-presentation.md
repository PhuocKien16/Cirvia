# 0020 — D3: Search, Requests và Friends

Ngày 16/11/2026. Chỉ thay Flutter presentation; không đổi API/database/auth/controller/router.

Tham chiếu chính thức do người dùng cung cấp: `mobile/assets/branding/search.html`, `addfriends.html`. Đây là bản lưu trang có phần preview DIL. QA trích riêng DOM preview và CSS cục bộ, bỏ script/trang chat, render viewport 360/430 để đối chiếu. Không đưa dữ liệu ví dụ của mẫu vào runtime Flutter; pubspec chỉ đăng ký PNG logo hiện có.

Tái sử dụng CommunityTheme D1/D2, ProfileAvatar, BottomNavBar và các controller được inject. Thêm CommunityPage làm scope presentation riêng cho ba danh sách và destination lời mời từ Notification, cùng ô tìm kiếm, chip, segment và trạng thái danh sách dùng chung. Root theme, Home/PostCard/Settings/Auth và Profile D2 giữ nguyên.

UserSearch DTO không chứa quan hệ. Search truyền `UserSearchController.relationships` hiện có vào card; `RelationshipActions.compact` gọi lại controller/endpoint quan hệ đã có, chỉ tải ở lifecycle của hàng, không gọi HTTP hay fetch trong build. Chưa xác minh/lỗi không hiện Kết bạn giả; busy khóa thao tác và chỉ đổi trạng thái sau xác nhận server. Compact mode không thay chế độ Profile D2.

FriendResponseButtons dùng Expanded, gap 8dp và chiều cao cơ sở 48dp, tăng theo text scale. Card danh sách và sheet compact tái sử dụng widget này; `_respond` giữ request ID/version/action hiện có. Segment vẫn dùng DefaultTabController/TabBarView để giữ swipe, refresh và pagination. Chip pending dùng tổng server, hiển thị dấu — trước lần tải đầu hoặc khi lỗi.

Friends giữ totalFriends tách biệt matchedTotal, count/list quyền owner/accepted và controller riêng cho third-party list. Hủy kết bạn vẫn qua UnfriendMenu/dialog/version/lock cũ. Không sao chép implementation Bottom Navigation hay Public Profile.

Kiểm tra và giới hạn native/emulator: [báo cáo D3](../reports/d3-friends-user-search-redesign.md). Dừng sau D3, không triển khai D4.
