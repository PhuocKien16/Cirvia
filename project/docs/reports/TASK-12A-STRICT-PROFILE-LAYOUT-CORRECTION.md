# Task 12A — Strict Profile Layout Correction

Ngày 13/11/2026. Đây là sửa presentation của Profile theo thứ tự yêu cầu, không phải tính năng hay redesign mới. Lượt trước chỉ thêm thống kê Bạn bè, còn giữ hai thống kê bài viết cũ và đặt Edit cạnh avatar, nên chưa đáp ứng bố cục.

## Ảnh trước/sau thực tế

Ảnh chụp nguyên bản từ APK Android, cùng tài khoản **Cirvia Demo User**, phiên đăng nhập hiện có và REST `http://10.0.2.2:8888/api/v1`. Không tạo dữ liệu mẫu hoặc chỉnh ảnh. Trước/sau đều nhận cùng tên, bio `helo`, ngày tham gia tháng 11/2026, 1 bài viết và 1 bạn bè.

| Trước — 360dp | Sau — 360dp |
| --- | --- |
| ![Profile trước khi sửa, ba thống kê và Edit cạnh avatar](assets/task12a-profile-ui/before-360.png) | ![Profile sau khi sửa, hai thống kê và hai nút đúng vị trí](assets/task12a-profile-ui/after-360.png) |

[Ảnh sau ở 430dp](assets/task12a-profile-ui/after-430.png):

![Profile sau khi sửa ở 430dp](assets/task12a-profile-ui/after-430.png)

Viewport tạm thời 720×1600/density 320 (360dp) và 860×1720/density 320 (430dp). Đã trả emulator về physical 2076×2152/density 390 sau chụp; không đổi Android config hoặc tắt emulator/backend của người dùng. Cài APK bằng `adb install -r`, giữ app data/avatar/phiên đăng nhập; không clear app.

## Widget cũ đã bỏ

- `_buildProfileHeaderCard`: bỏ header cũ cao 90dp, Edit nằm cùng hàng avatar và nút lời mời nằm trước thống kê. Thay bằng `_buildProfileHeader`, chỉ chứa cover/avatar/thông tin.
- `_statsContent` và `_buildStatColumn`: bỏ toàn bộ hàng có “Bài chưa xóa”, “Bài công khai” và cột Bạn bè bổ sung. Không giữ hàng cũ sau một hàng mới; không còn hai label legacy trong presentation Profile.
- `_buildTabsBar`, `_buildTabItem`, `_selectedTabIndex`, `_buildPhotosTab` và `_resolveImageUrl` chỉ phục vụ tab ảnh cũ: thay thanh tab bằng heading “Bài viết của tôi” rồi danh sách PostCard hiện có. Ảnh trong bài viết vẫn được PostCard hiển thị; không thay PostCard hay repository/pagination.

## Hierarchy cuối của My Profile

```text
ListView / RefreshIndicator
  Cover gradient mint toàn chiều rộng — 112dp
    Avatar 100dp bên trái, chồng mép cover, viền trắng 4dp
  Display name
  Biography (nếu dữ liệu có)
  Join date từ user.createdAt (nếu dữ liệu có)
  Row thống kê, gap 12dp
    Expanded: Bài viết
    Expanded: Bạn bè (click mở /friends)
  Row action, gap 12dp
    Expanded: Chỉnh sửa hồ sơ — filled mint, chữ trắng, pencil
    Expanded: Lời mời kết bạn — outlined, user-plus
  Bài viết của tôi
  PostCardWidget từ controller, các callback hiện có
  Loading / error / empty / tải thêm theo controller hiện có
```

Hai tile thống kê có cùng kiểu Card, width và height 92dp ở text scale 1. Hai nút cùng height 72dp, cùng shape từ button theme, padding và available width; không có Edit cạnh avatar. Native hierarchy xác nhận ở 360dp mỗi tile/nút rộng 158dp, ở 430dp rộng 193dp; stats cao 92dp, buttons cao 72dp, gap 12dp ở cả hai viewport. Test thêm text scale 130% cho cặp nút, full label vẫn hiển thị.

Public Profile dùng cùng cover/thông tin/hai thống kê; heading “Bài viết” theo ngữ cảnh người khác. Giữ RelationshipActions của người khác dưới thống kê, không đưa quyền sửa hồ sơ của người khác vào UI. Backend và controller vẫn quyết định count/list privacy: restricted hiển thị khóa + “Chỉ bạn bè”, không hiện số giả hoặc cho click. Không thay policy Task 12A đã triển khai.

## Dữ liệu và thao tác được giữ

- Count Bài viết lấy `ProfileController.totalPostCount`, tức metadata `totalElements` của API đang dùng, không tính số card đã tải hay thêm filter trong widget. Count Bạn bè vẫn từ FriendsController (own) hoặc optional friendsCount (public), không hardcode.
- Name/bio/avatar/join date giữ dữ liệu User/PublicProfile hiện có; join date dùng DateFormatter với `createdAt`, không lấy ngày hiện tại để thay thế.
- Edit vẫn `/edit-profile`, giữ lựa chọn ảnh, form và refresh sau save; Requests vẫn `/friend-requests`; Friends vẫn `/friends` với owner ID đúng ngữ cảnh. Callback post edit/delete/like/comment/detail và `loadMorePosts` giữ nguyên.
- Trên APK thật đã mở Edit (không lưu), Requests, Friends của mình, Public Profile của bạn đã ACCEPTED và Friends List của người đó. Không gửi/accept/unfriend/block hoặc thay nội dung tài khoản trong lượt kiểm tra UI.
- Không sửa controller, model, DTO, repository, API, auth, router, schema, Flyway, package, lockfile, theme/token, PostCard, BottomNavBar, Web Admin, rule/guard/CI. Đối chiếu hash với bản lưu trước task xác nhận chỉ 5 file source/test bên dưới thay đổi; giữ dirty/untracked từ các task trước.

## Kiểm tra đã chạy

| Kiểm tra | Kết quả thực tế |
| --- | --- |
| `flutter test --no-pub test/profile_layout_test.dart` | **7/7 PASS**: thứ tự và geometry ở 360/430dp, đúng 2 tiles, không legacy labels, ngày/count từ dữ liệu, route Edit/Requests/Friends, reload sau save, pagination, public privacy, cặp nút 130% text |
| `flutter test --no-pub test/friend_privacy_test.dart test/profile_controller_test.dart` và các lượt liên quan | Đã chạy trong quá trình sửa; các lỗi layout ban đầu được sửa, không bỏ assertion hoặc cập nhật snapshot để vượt test |
| `flutter test --no-pub` | **127/127 PASS**, gồm Profile/Friends/Notifications/Blocking/Search/Posts/Comments regression |
| `flutter analyze --no-pub` | Exit 1 do **27 info có sẵn**; không error/warning hoặc lint mới trong các file sửa |
| `flutter build apk --debug --no-pub --dart-define=DATA_MODE=api --dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1` | PASS, assembleDebug 43.1 giây; `mobile/build/app/outputs/flutter-apk/app-debug.apk` |
| APK native 360dp/430dp | PASS theo ảnh/hierarchy mới: đúng 2 thống kê, đúng hai nút, không overflow; dữ liệu REST thật và các route trên hoạt động |
| `scripts/check_structure.ps1` | PASS |
| Scope/whitespace check file task | **5 file source/test, 0 whitespace issues** so với trước correction; không có thay đổi backend/contracts/controller/router/model/repository |

Layout tests tải Roboto có sẵn trong Flutter SDK để mô phỏng typography Android của PostCard, không thay runtime font hoặc thêm asset/dependency. Các test privacy có sẵn vẫn chạy như trước. Không có golden/snapshot baseline được tạo lại. Không chạy lại backend suite trong lượt sửa UI này; không lấy kết quả backend của task trước làm kết quả mới.

## File thay đổi

1. `mobile/lib/features/profile/presentation/screens/profile_screen.dart` — thay hierarchy, bỏ legacy row/tabs, giữ navigation/callback và pagination.
2. `mobile/lib/features/profile/presentation/widgets/profile_friends_statistic.dart` — cùng presentation tile với Bài viết, giữ nullable/privacy/click behavior.
3. `mobile/lib/features/profile/presentation/widgets/profile_statistic_tile.dart` — mới, tile chung cho đúng hai thống kê.
4. `mobile/lib/features/profile/presentation/widgets/profile_action_buttons.dart` — mới, row hai nút cân bằng.
5. `mobile/test/profile_layout_test.dart` — mới, geometry, data wiring, privacy, navigation/pagination/layout tests.
6. Báo cáo này và 3 PNG trong `project/docs/reports/assets/task12a-profile-ui/`.

## Chênh lệch còn lại

Không còn chênh lệch về hierarchy My Profile đã yêu cầu: hàng ba thống kê cũ đã bị xóa, không chỉ ẩn hoặc đặt cạnh hàng mới. Ngày/bio không có trong API thì UI không tự bịa dữ liệu; lỗi mạng/loading giữ trạng thái hiện có và count chưa biết dùng dấu “—”. Public profile giữ quyền/context khác My Profile như mô tả bên trên.

27 lint info và cảnh báo Gradle/AGP/Kotlin hiện có vẫn giữ nguyên. REST/privacy backend không được thay trong task visual; dữ liệu từ tài khoản khác vẫn cập nhật theo các cơ chế refresh hiện có, không có push mới. Không stage/commit/push hoặc sửa file ngoài phạm vi correction.
