# D2 — My Profile & Public Profile

Triển khai ngày 16/11/2026. Chỉ thực hiện D2; D3 chờ người dùng duyệt.

## Giao diện trước và sau

Trước D2, Profile vẫn dùng mint, logo C vẽ bằng chữ, avatar/vòng viền tổng 100dp, nút cá nhân cao 72dp và tab theo theme cũ. Các thống kê Bài viết/Bạn bè và quyền riêng tư đã có sẵn, được giữ lại. Lời mời đến trước đây mở bảng phản hồi thay vì hiện hai nút ngay trên hồ sơ.

Sau D2: AppBar trắng, logo chính thức D1 ở My Profile, nút quay lại/Hồ sơ ở Public Profile; cover gradient Electric Blue → xanh nhạt → tint. Avatar ảnh thật/fallback hiện có nằm chính giữa ranh giới cover/body: cover 112dp, vòng avatar 88dp, top 68dp, tâm 112dp. Viền trắng 4dp; `Stack(clipBehavior: Clip.none)` và vùng cao 156dp dành đủ chỗ dưới avatar. Tên, bio tùy dữ liệu và ngày tham gia nằm dưới avatar; không sinh tagline/ngày giả.

Hai ô thống kê gọn, viền nhẹ, hai nút cá nhân bằng nhau cao cơ sở 48dp, tăng theo cỡ chữ. Tab Bài viết/Đã lưu có tint xanh dịu. Public dùng cùng header; trạng thái nhận lời mời có Chấp nhận/Từ chối ngang hàng với handler/busy lock cũ. Đã gửi lời mời vẫn mở thao tác hủy hiện có; Bạn bè vẫn có menu hủy; Block/Unblock giữ flow cũ. Không thêm tính năng Message/Follow/Story. Nút Chat trên Bottom Navigation D1 vẫn có phản hồi chưa khả dụng như trước.

Kiểm tra chữ 200% phát hiện tràn AppBar khoảng 0,5px tại 360dp; `FittedBox(scaleDown)` trong title Profile giải quyết lỗi mà không đổi widget logo D1.

## File thay đổi

| File | Lý do |
|---|---|
| `mobile/lib/features/profile/presentation/screens/profile_screen.dart` | Scoped theme, AppBar, hình học avatar, tab, thống kê gọn, màu empty/loading/error; không hiện owner actions ở public route |
| `mobile/lib/features/profile/presentation/widgets/profile_action_buttons.dart` | Hai nút 48dp, bằng chiều rộng, blue/outline, nhãn đầy đủ và scale chữ |
| `mobile/lib/features/profile/presentation/widgets/profile_statistic_tile.dart` | Surface trắng, viền slate nhẹ, typography đồng bộ |
| `mobile/lib/features/friend_requests/presentation/widgets/relationship_actions.dart` | Opt-in `profileStyle`, hai nút nhận lời mời gọi handler/version/busy hiện có |
| `mobile/lib/shared/theme/community_theme.dart` | Thêm hai token tint/cover dùng chung; không đổi root AppTheme |
| `mobile/test/profile_layout_test.dart` | Hình học 50/50, kích thước, matrix tên/bio dài, thiếu metadata, public privacy, cặp nút/handler/busy |
| `project/docs/decisions/0019-d2-profile-presentation.md` | Quyết định phạm vi/UI |
| Báo cáo này và `assets/d2/*` | Ảnh trước/sau và kết quả kiểm tra thật |

Các widget D1 tái sử dụng: BottomNavBar nguyên trạng, PostCardWidget nguyên trạng, CirviaWordmark/asset chính thức, ProfileAvatar với props màu có sẵn, NotificationBell. ProfileFriendsStatistic tiếp tục biểu diễn quyền từ dữ liệu server. Không tạo bản PostCard hoặc navigation mới.

## Dữ liệu, quyền và điều hướng

- My Profile: `/profile`, thông tin từ AuthController/currentUser đã xác minh; posts từ `getMyPostsPaginated`, tổng `totalElements`, không đếm trang đang tải. Giữ nguyên quy tắc bài đủ điều kiện hiện tại (kể cả cách thể hiện bài bị ẩn), không diễn giải lại tổng server.
- Public: `/public-profile` với ID thật; dữ liệu từ `getUserPostsPaginated` và `getPublicProfile`, không hiển thị email/status riêng tư. Các lối vào hiện có từ AuthorIdentity, tìm kiếm, FriendCard, FriendRequestCard, thông báo và danh sách chặn giữ nguyên router/DI.
- Own friends: FriendsController lấy `totalFriends` từ `/friends`. Public `friendsCount` lấy từ `/users/{id}`. Backend `FriendVisibilityService` chỉ cấp tổng/danh sách khi là owner hoặc accepted friends và không bị block; null hiện khóa/Chỉ bạn bè, không giả 0. Backend còn kiểm tra quyền ở endpoint danh sách; UI không tự cấp quyền.
- Trong lúc tải/lỗi chưa có dữ liệu, thống kê dùng dấu `—`; dữ liệu tổng hợp đã có không bị thay bằng fake zero. Blocked profile tiếp tục restricted/unblock cũ.
- Chỉnh sửa hồ sơ, Cài đặt, Lời mời kết bạn, Friends List, tạo/sửa/xóa bài, Like/Comment/Bookmark/Share hiện có, Post Detail, refresh/pagination đều giữ callback/route/controller. Saved chỉ ở own Profile. Giữ session state tab/scroll, guard account ID và hành vi Profile→Feed quay lại route cũ của Task 20.

## Kiểm tra đã chạy

| Kiểm tra | Kết quả |
|---|---|
| `flutter test --no-pub --reporter expanded` | **266 passed** |
| Matrix Profile | Own/Public 360/430dp × text 100/130/200%, tên/bio Việt dài; không overflow |
| Hình học | Avatar 88dp, left 16dp, tâm đúng đáy cover; name không đè avatar; 2 stats/2 nút cân đối |
| Incoming | Accept/Reject gọi đúng request/version/action, disabled khi pending, không gửi lặp |
| Hồi quy | Friend privacy, block/unblock, Saved/Like/Comment, account switch/cache, routes, pagination trong full suite |
| `flutter analyze --no-pub` | **0 errors, 0 warnings, 16 info có sẵn**, exit 1 do info |
| APK QA riêng | Build debug x64 thành công, API test 18080, entrypoint test riêng có sẵn |
| APK chính | Build debug x64 thành công, `lib/main.dart`, API 8888, đúng package `vn.cirvia.cirvia_mobile` |
| Cài đặt APK chính | Install `-r` thành công; SHA256 APK trên emulator trùng bản build; MainActivity ở foreground, không có fatal AndroidRuntime; health 8888 UP |
| Native + API thật | 10 checks đạt: Login A, dữ liệu Saved, Edit, Settings, Requests, own Friends, public không owner controls, public Friends List, khóa non-friend và cặp nút incoming |

Log đầy đủ nằm ở `mobile/build/d2-tests-final.log`, `mobile/build/d2-analyze-final.log` (local ignored). Không đổi lint/rule, không cập nhật dependency để làm sạch thông báo ngoài phạm vi.

APK chính: `mobile/build/d2-cirvia-debug.apk`, 74.717.323 bytes, SHA256 `78C6C00A70C6326D621FC9EBBFE45DB883E61EDEBA0ABB712776D464ADEE1B99`. Engine chỉ có `lib/x86_64/libflutter.so`, dành cho emulator x64 trong lượt này, chưa phải bản ARM để phân phối điện thoại. [Metadata](assets/d2/apk.json).

## Ảnh thực tế

Ảnh do Android/Flutter chạy trên Pixel_9_Pro API 37 x64, density 480, kết nối API/MySQL test hiện có của Task 20. Đây là dữ liệu đã lưu trên server riêng, không phải mock repository hoặc mockup; D2 không seed thêm dữ liệu. Không chụp password/OTP/token/email đăng nhập.

| Màn | Trước | Sau |
|---|---|---|
| My Profile 360dp | [Trước](assets/d2/before-own-360.png) | [Sau](assets/d2/after-own-360.png) |
| My Profile 430dp | [Trước](assets/d2/before-own-430.png) | [Sau](assets/d2/after-own-430.png) |
| Đã lưu 360dp | [Trước](assets/d2/before-saved-360.png) | [Sau](assets/d2/after-saved-360.png) |
| Chữ hệ thống 130% | — | [My Profile](assets/d2/after-own-360-130.png) |
| Public accepted friend | — | [Bạn bè](assets/d2/after-public-friend-360.png) |
| Public non-friend | — | [Chỉ bạn bè](assets/d2/after-public-nonfriend-360.png) |
| Public incoming request | — | [Chấp nhận/Từ chối](assets/d2/after-public-incoming-360.png) |

## Diff và giới hạn

So sánh với snapshot ngay trước D2 ở `mobile/build/d2-before/manifest.json`, vì working tree đã có nhiều thay đổi Task 7–20/D1 chưa commit. Sáu file implementation/test: **+299 / −113 dòng**; [chi tiết](assets/d2/diff-summary.txt). Hai tài liệu D2 và evidence là file mới. Không gộp diff các task trước vào D2.

Logo SHA256 vẫn `7B1A3B90D9EA4ECB2382DB7ECA815A8410DEA5DD0455CF4CFEB503B2BE2B5C77`; lockfile vẫn `AF8D8F587E747651717B224976B817B7882453977681E9409A10135A989F6CDA`. Backend/database/migrations/auth/router/controllers/domain/data/pubspec/Android không sửa trong D2.

Không có thiết bị vật lý trong lượt này; kiểm tra Android dùng emulator. Ảnh public pending-sent/blocked/error không nằm trong bộ capture bắt buộc; các trạng thái đó có hồi quy tự động, không báo là đã thao tác native. Không thực hiện mutation accept/reject/block/unfriend trên dữ liệu test chỉ để chụp ảnh. Share vẫn giữ phản hồi chưa khả dụng, không thêm API Share. Build có cảnh báo công cụ Gradle/Kotlin hiện có; không nâng phiên bản ngoài phạm vi.

Các hồ sơ trong bộ capture dùng avatar fallback và không có bio; ảnh avatar thật/bio dài chưa có capture native riêng. Đường render ảnh/avatar hiện có được tái sử dụng, còn tên/bio dài và thiếu metadata được kiểm tra trong widget tests. [Kết quả native](assets/d2/after-checks.json) và [hash source cuối](assets/d2/source-final.json) đi kèm báo cáo.

Ở lượt cài cuối, `am start -W` chờ khoảng 18 giây rồi báo timeout; kiểm tra sau đó xác nhận MainActivity là top resumed/focused, có frame render và không có fatal AndroidRuntime. Host còn khoảng 356MB RAM trống trong lúc đóng gói, nên lượt này không dùng để kết luận tốc độ khởi động. [Bằng chứng cài đặt/hash/health](assets/d2/install.json). Kích thước emulator đã trả về 1280×2856 và font scale 1.0.
