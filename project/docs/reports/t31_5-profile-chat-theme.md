# T31.5 — Profile, Chat UI và Light/Dark toàn Flutter app

Ngày hoàn tất source/kiểm thử: **20/11/2026**, Asia/Bangkok. Chỉ T31.5; không T32/T33, không commit/push.

| Giai đoạn | Trạng thái | Kết quả thực tế |
|---|---|---|
| P1 | DONE | Hai nút Bạn bè/Nhắn tin cùng hàng, dropdown và xác nhận có tên; 27 test pass |
| P1-B | DONE | Dùng BottomNavBar gốc trên Public Profile; 4 test navigation và 29 test Profile/Chat pass |
| P2 | DONE | Chỉ TEXT có bubble; media/card không khung xanh; 37 test pass |
| P3 | DONE | System/Light/Dark, persist/restore, palette toàn app; 45 test mục tiêu pass |
| P4 tự động | DONE | Full Flutter suite **607/607 pass**, analyze không error/warning |
| P4 Android/hai thiết bị | PARTIAL | Chưa build/run/cài APK hoặc nghiệm thu thiết bị trong T31.5 theo giới hạn người dùng |

Số test từng giai đoạn có giao nhau; không cộng các hàng thành tổng số test độc lập.

## Kết quả triển khai

**Profile:** Accepted friend hiển thị `[✓ Bạn bè ▾] [Nhắn tin]`, gap 10 dp, cùng chiều rộng/chiều cao, hỗ trợ chữ phóng lớn. Dropdown nằm dưới nút, xác nhận `Hủy kết bạn?` có tên người dùng. Dùng mutation/version/controller thật; không đổi quan hệ trước khi server xác nhận. Trong khi chờ khóa thao tác lặp; lỗi có Thử lại và xác nhận lại. Sau thành công quay về action nonfriend. Giữ header/post overflow, policy block/nonfriend/own và lịch sử Chat.

**Public Profile navigation:** Nguyên nhân là `_isPublic ? null : BottomNavBar(...)` trong Scaffold của Profile. App dùng Navigator/MaterialPageRoute riêng từng màn hình, không có shell lồng. Bản sửa đặt **BottomNavBar hiện có** vào chính Scaffold Profile, kể cả hồ sơ không khả dụng. Observer dùng RouteSettings để giữ tab nguồn; Back giữ route/state trước đó, chọn tab tận dụng route đã có hoặc bỏ các màn chi tiết tạm. Không thêm Scaffold/bar thứ hai. Auth guard, own Profile và fullscreen Chat/media giữ chính sách cũ.

Đã kiểm bằng widget navigation: Feed → tác giả → Profile → Back, Friends → Profile → chuyển Chat → Android Back, Inbox → Conversation header → Profile → Back, và authenticated Public Profile root → khởi tạo tab chính. Các đường Search/Notifications giữ route `/public-profile` với ID thật; full suite có kiểm tra entry/arguments/back hiện có của các feature này.

**Chat:** Bubble text gửi vẫn `#2563EB`, nhận dùng surface theo theme. Ảnh/video và Shared Post Card render trực tiếp, metadata nằm ngoài. Shared card có viền 1 dp, surface trung tính; bài ẩn/xóa/không có quyền chỉ hiện `Bài viết không còn khả dụng`, không ảnh/tác giả/nội dung cũ. Luồng mở bài và revalidate T30 giữ nguyên.

Ảnh vẫn đi qua authorized bytes từ ChatMediaController. Future giữ qua rebuild/theme change; attachment mới được tải lại. Đã sửa lỗi retry thất bại trước khi FutureBuilder gắn listener; UI vẫn nhận lỗi và hiện Thử lại. Tile có chiều rộng/tỷ lệ giới hạn. DTO video không có thumbnail, nên dùng placeholder trung tính có icon/nút phát/duration thật; không tạo thumbnail giả hoặc URL công khai. Viewer/player/upload không đổi; fullscreen media có dark chrome và system icons sáng.

**Giao diện:** Settings → Giao diện có Hệ thống/Sáng/Tối. Lưu riêng khóa `cirvia.appearance.mode` qua SharedPreferences đã có; đọc trước runApp. Đổi ngay, không logout, không dựng lại Navigator, không reset scroll, không gọi API do đổi theme. Lỗi lưu có phản hồi/thử lại; giá trị không hợp lệ/lỗi đọc về System. Các scope Auth/Community/Settings kế thừa brightness.

Đã chuyển màu ngữ nghĩa trong Auth, Feed/Post Detail/Create/Edit, Comments/Reactions/Emoji, Profile/Edit Profile/Friends/Search, Chat/Notifications, Saved/Reports, Settings và shared components. Màu nền CTA, badge, bubble gửi giữ Electric Blue; chữ trên nền thương hiệu trắng. Nền/chữ/link/border/error/placeholder/nav đổi theo ThemeData/ColorScheme chung. Không thay Web Admin theme.

Thay đổi bootstrap/router/local preference được người dùng giao rõ; tác động và quyết định tại [ADR 0040](../decisions/0040-t31_5-profile-chat-theme.md).

## Test đã chạy

Flutter tests/analyze chạy trong **`.guard/t31_5/test-project` trên E**, không chạy từ project Android. Không pub get/upgrade, không sửa package/lockfile hoặc scripts/rules kiểm tra. SDK và dependencies có sẵn được dùng lại, cache mới/tạm trên E.

Lệnh tương đương đã thực thi bằng Dart + Flutter tool snapshot hiện có:

```text
flutter analyze --no-pub --no-fatal-infos .guard/t31_5/test-project
flutter test --no-pub --reporter expanded
```

| Evidence | Kết quả |
|---|---|
| `.guard/t31_5/p1-tests.log` | 27 pass |
| `.guard/t31_5/p1b-tests.log`, `p1b-retest.log` | 29 existing pass; sửa thao tác chọn entry trong fixture, 4 navigation pass |
| `.guard/t31_5/p2-tests.log`, `p2-retest.log` | 26 existing pass; sau sửa race retry ảnh, 11 renderer/media pass |
| `.guard/t31_5/p3-final-tests.log` | 45 pass: Profile/Chat/theme/navigation, light/dark 360/393/412, Notifications/unread |
| `.guard/t31_5/p4-final-full-tests.log` | **607 pass**, exit 0 |
| `.guard/t31_5/p4-final-verified-tests.log` | **25 pass**, kiểm lại render với font thật và image Future giữ qua đổi Light → Dark, retry lỗi |
| `.guard/t31_5/p4-final-analyze.log` | exit 0; **0 error, 0 warning**, 5 info cũ |

Full run đầu có 598 pass/9 fail, tất cả do một assertion D1 cũ buộc AppTheme và CommunityTheme khác màu. T31.5 thống nhất palette, nên test nay xác nhận chính xác `#2563EB` và cùng brand; giữ toàn bộ assertion bố cục. Full suite chạy lại và pass 607. Không sửa guard, rule hoặc snapshot để né kiểm tra.

Sau full run, chỉ bổ sung font thật cho ảnh fixture và assertion ảnh không fetch lại khi chuyển Light → Dark. Test mới cần advance 300 ms cho animation MaterialApp trước khi đọc brightness, vì ảnh cố ý còn pending. Hai file liên quan đã kiểm lại 25/25 pass; source ứng dụng không đổi sau full run.

Năm info còn lại: hai `withOpacity`, hai API Radio deprecated trong ReportModalBottomSheet và một `prefer_const_constructors` trong post_controller_test có trước T31.5. Không có error/warning mới.

## Phạm vi và output build

Đối chiếu SHA-256 với baseline đầu T31.5: Backend source/Flyway, Web Admin source, contracts, business controllers/domain/data/core, Android source/config, pubspec/lockfile và scripts đã kiểm tra không thay đổi. Không chạy migration hoặc thao tác DB. Runtime không thêm mock repository; fixtures chỉ dùng trong test.

Source thiếu `mobile/assets/branding/cirvia_logo.png` dù pubspec đã khai báo. Đã khôi phục đúng logo có sẵn từ bản sao T31, cùng SHA-256 với asset Web Admin: `7B1A3B90D9EA4ECB2382DB7ECA815A8410DEA5DD0455CF4CFEB503B2BE2B5C77`. Không đổi logo/manifest.

**Không thể khẳng định inventory `mobile/build` giữ nguyên trong toàn phiên.** Baseline có 1.727 file; lần đối chiếu có 1.731 file, thêm 4 timing logs JNI và 50 file khác đổi metadata, gồm APK. Log daemon Gradle ghi nhận yêu cầu riêng tại `mobile/android` từ **00:29:44 đến 00:31:56**, APK ghi lúc **00:31:43**. Không có lệnh Android build/run/clean/Gradle trong các thao tác T31.5 này; các lần test đều dùng source mirror. Caller của yêu cầu Gradle đó chưa xác định, không quy cho người dùng hoặc một công cụ cụ thể. Không xóa/khôi phục output của tiến trình khác, không coi APK đó là bằng chứng kiểm thử T31.5.

Evidence: `.guard/t31_5/mobile-build-before.json`, `mobile-build-after.json`, `mobile-build-diff.json`, `gradle-evidence.txt`, `process-audit.json`.

## Bằng chứng hình ảnh và giới hạn

Ba ảnh mới người dùng nhắc đến không có attachment truy cập được trong hội thoại/workspace hiện tại. Đã đối chiếu ảnh Profile cũ `.guard/t29/t29-final-friend-profile.png` với source và lỗi mô tả trong đặc tả. Không tuyên bố so khớp pixel với ba ảnh chưa có.

Các ảnh sau là **render widget test với fixture**, phục vụ duyệt màu/bố cục; không phải ảnh Android/API thật:

- [Profile sáng 360](assets/t31_5/profile-light-360.png) · [Profile tối 360](assets/t31_5/profile-dark-360.png).
- [Chat sáng 360](assets/t31_5/chat-light-360.png) · [Chat tối 360](assets/t31_5/chat-dark-360.png).

## Ma trận nghiệm thu trên hai thiết bị sau khi được phép

| Ca kiểm tra | Tự động đã kiểm | Android/API thật còn cần kiểm |
|---|---|---|
| Friend Profile | Hai nút ngang bằng, 360/393/412, chữ 150%, light/dark | Chạm, focus/TalkBack, safe area/gesture thực |
| Unfriend | Cancel, confirm có tên, version, khóa lặp, lỗi/retry, nonfriend | Hai tài khoản, API server thật, không mất lịch sử Chat |
| Navigation | Feed/Friends/Chat header/direct profile, Back/tab reuse, own Profile suite | Deep link/push thực, scroll/back gesture và tab qua nhiều lượt |
| Ảnh/video | Renderer không frame, authorized source/retry/future, duration thật | Gửi hai chiều, portrait/landscape/tall, full-screen, play/seek/mute và lỗi mạng |
| Shared post | Không frame, mở đúng route, unavailable không metadata | Ẩn/xóa/đổi quyền sau khi gửi, hai tài khoản, thumbnail thật |
| Theme | Persist/restore/System, đổi tức thì, không reset session/nav/scroll | Cold restart, đổi OS theme, tất cả screen và overlay đang mở trên Android |
| Comments/Reactions/Emoji | Full suite hiện có, Unicode/reply/draft/limits | Bàn phím Android/IME, emoji fallback và modal với text lớn |
| Unread/Notifications | REST/WS/read/unread/controller suite, tab All/Chat không ACK nhầm | Hai thiết bị realtime, background/reconnect, read receipts/badges thật |

Không phát sinh bước build/run hoặc T32 tự động từ ma trận này.

## File đổi

Danh sách đầy đủ so với baseline: [t31_5-profile-chat-theme-files.json](t31_5-profile-chat-theme-files.json).

Các điểm chính: `mobile/lib/main.dart`, `app/app.dart`, `app/router/app_router.dart`; `shared/theme/{app_theme,community_theme,theme_controller}.dart`; `shared/widgets/{main_navigation_scope,media_stage,bottom_nav_bar,community_page}.dart`; Profile screen, UnfriendMenu, StartChatButton; ChatMessageBubble/ChatMediaTile/SharedPostCard; SettingsScreen/AppearanceSettings. Các screen/widget còn lại chỉ chuyển màu semantic/const cần thiết cho theme. Thêm 5 file test T31.5, cập nhật hai test Friends/D1 theo hành vi được giao; ADR, báo cáo và bốn ảnh render.
