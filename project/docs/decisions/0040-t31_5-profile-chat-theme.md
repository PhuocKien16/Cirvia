# 0040 — T31.5 Profile, Chat media và giao diện Flutter

Ngày: 20/11/2026. Phạm vi được giao: P1 → P1-B → P2 → P3 → P4. Chỉ Flutter; không T32.

## Phạm vi integration được người dùng giao rõ

T31.5 yêu cầu lưu và khôi phục giao diện toàn app, cùng khôi phục điều hướng trên Public Profile. Theo CHANGE-POLICY, các thay đổi cấu trúc này được ghi nhận tại đây; không cần xin lại quyền cho yêu cầu đã giao.

- `mobile/lib/main.dart`: đọc lựa chọn giao diện trước `runApp` để tránh khung hình sáng khi đã chọn Tối.
- `mobile/lib/app/app.dart`: inject `ThemeController`, `theme/darkTheme/themeMode`, hệ màu system UI và một NavigatorObserver. Giữ nguyên auth guard, khóa Navigator, vòng đời phiên và các scope Chat/Reactions/Share.
- `mobile/lib/app/router/app_router.dart`: chuyển tiếp `RouteSettings` gốc cho các `MaterialPageRoute`, giữ tên route, arguments và danh sách màn hình hiện có. Không thêm endpoint hoặc đổi quyền.
- `shared/theme/theme_controller.dart`: adapter SharedPreferences đã có trong dependency, chỉ lưu khóa không nhạy cảm `cirvia.appearance.mode` với `system/light/dark`. Không đọc/ghi dữ liệu auth, không đồng bộ backend, không nâng package hoặc lockfile. Lỗi ghi giữ lựa chọn cho phiên hiện tại, có thông báo và thử lại; khôi phục giá trị không hợp lệ/lỗi đọc về System.

Backend, Flyway V1–V15, API/schema, WebSocket, repositories, business controllers, core/auth storage, Android, manifests và scripts/rules giữ nguyên. Không chạy Android build/run/clean.

## P1 và P1-B

Public Profile đang dùng `Scaffold` riêng trên Navigator tên route, không có GoRouter/ShellRoute hay một shell lồng. Điều kiện `_isPublic ? null : BottomNavBar(...)` là nguyên nhân mất thanh Cirvia.

Public Profile nay đặt **component BottomNavBar gốc** vào chính Scaffold hiện có, cả trạng thái hồ sơ không khả dụng. `MainNavigationObserver` theo dõi route thực và nguồn tab; khi chọn tab, pop về route đã có để giữ state/scroll, hoặc bỏ các route chi tiết tạm trước khi mở tab mới. Không tạo Scaffold/tab bar thứ hai. Chat conversation và media viewer giữ toàn màn hình. Direct authenticated Public Profile dùng Home context theo chính sách một initial route; chọn tab thiết lập route chính và vẫn đi qua auth guard. Own Profile giữ hành vi đã có.

Bạn bè ACCEPTED dùng `UnfriendMenu(profileButton: true)` làm toàn bộ nút trái, cùng `StartChatButton` phải, cùng chiều cao/radius, gap 10 dp. Dropdown dưới nút, xác nhận có tên, mutation/version và khóa bận qua FriendsController hiện có. Không cập nhật quan hệ lạc quan, không xóa chat. Nonfriend/block/own vẫn theo policy cũ. Header/post overflow không bị xóa.

## P2

`ChatMessageBubble` phân nhánh theo `ChatMessageType`: chỉ TEXT có khung text. IMAGE/VIDEO/SHARED_POST render media/card trực tiếp, caption ảnh/video độc lập, metadata nằm ngoài. Shared Post Card dùng surface và viền 1 dp, giữ toàn bộ điều kiện che metadata và mở bài gốc từ T30.

Ảnh vẫn nhận bytes từ ChatMediaController có xác thực; giữ Future qua theme rebuild và tải lại khi attachment/controller đổi. Lỗi retry xảy ra trước khi FutureBuilder gắn lại listener được bắt sớm, trong khi FutureBuilder vẫn nhận lỗi để hiện trạng thái thử lại.

Attachment DTO hiện có width/height/duration, **không có video thumbnail**. Video dùng placeholder trung tính có icon, nút phát và duration thật; không dựng ảnh giả hoặc tải video qua URL công khai. Tile có giới hạn chiều rộng và tỷ lệ; viewer/player/upload không đổi.

## P3

`AppTheme` cung cấp ThemeData sáng/tối và ColorScheme chung; `CommunityColors` chứa các cặp màu ngữ nghĩa. Các scope Auth/Community/Settings kế thừa brightness thay vì ép light. Đã rà các component thuộc Auth, Feed/Post/Comments/Reactions, Profile/People/Search, Chat/Notifications, Settings/Saved/Reports và shared widgets.

Nền nút chính, badge và bong bóng TEXT gửi giữ Electric Blue `#2563EB`, chữ trên màu thương hiệu trắng. Link/icon trên nền tối dùng sắc xanh sáng hơn để đọc được. Surface, chữ, border, lỗi, picker, placeholder và bottom navigation lấy màu theo Theme. Fullscreen media dùng `MediaStage` với dark chrome và system icons sáng ngay cả khi app đang Sáng.

Settings → Giao diện mở bảng chọn Hệ thống/Sáng/Tối. Modal tự resolve theme theo lựa chọn/OS để đổi ngay khi còn mở. Không thay Navigator, session hoặc kích hoạt fetch trong thao tác đổi theme. Các màu cố định còn lại là brand, màu trạng thái hoặc overlay ảnh/video có chủ đích.

## Bằng chứng và nghiệm thu

Kiểm thử trong bản sao source trên E tại `.guard/t31_5/test-project`; không xuất output vào `mobile/build`, không chuyển cache sang C. Test fixtures chỉ ở `mobile/test`, runtime vẫn dùng repository thật.

Báo cáo `project/docs/reports/t31_5-profile-chat-theme.md` ghi lệnh/kết quả thực tế, ảnh render widget, inventory phạm vi và ma trận nghiệm thu hai thiết bị. Ảnh render từ widget test không được coi là ảnh chạy Android/API thật. Ba ảnh đính kèm mới không truy cập được trong hội thoại/workspace hiện tại; ảnh Profile T29 sẵn có và mô tả lỗi trong đặc tả được dùng làm bằng chứng thay thế có nêu giới hạn.
