# D3 — Friends & User Search

Ngày triển khai: 16/11/2026. Branch `main`; working tree có sẵn các thay đổi Task 7–20/D1/D2 chưa commit, được giữ lại. Phạm vi D3 là Flutter presentation; không chuyển sang D4.

## Tham chiếu và kết quả UI

Người dùng cung cấp `mobile/assets/branding/search.html` và `addfriends.html`. Hai file là bản lưu trang có chứa preview UI thật. Đã trích riêng phần DOM/CSS của “Khám phá mọi người” và “Lời mời kết bạn”, không chạy script/trang chat gốc và không dùng ảnh Internet hoặc AI mockup. Ảnh `reference-*` là render HTML mẫu tại viewport 360/430; ảnh `legacy-before-*`, `legacy-b-*`, `legacy-c-*`, `d-*` là capture ứng dụng Flutter chạy thật.

- Search: nền slate nhạt, heading đúng nhãn, input trắng bo 12dp, clear chỉ khi có nội dung, section Kết quả tìm kiếm, card một cột, avatar 44dp, tên/bio hoặc quan hệ thật, action bên phải. Kết bạn filled blue; Bạn bè pale blue; pending/received/unavailable lấy trạng thái server.
- Requests: tiêu đề và chip tổng incoming pending, segment Đã nhận/Đã gửi nền tint với lựa chọn trắng, card trắng bo 16dp. Avatar 46dp, subtitle lời mời và timestamp thật trong tooltip. Chấp nhận/Từ chối bằng nhau, cao cơ sở 48dp, gap 8dp, primary blue/secondary trắng viền xám. Busy giữ hình học và khóa tap. Outgoing chỉ có Hủy lời mời và trạng thái chờ.
- Friends: tổng accepted thật tại header, input cùng Search, card avatar 48dp và public subtitle/timestamp hiện có. Owner vẫn có overflow Hủy kết bạn và dialog xác nhận. Third-party list giữ quyền server và không có owner actions.

## File Flutter sửa/thêm

| File | Mục đích |
|---|---|
| `features/user_search/presentation/screens/user_search_screen.dart` | Hierarchy Search, input/state dùng chung, truyền controller quan hệ đã inject |
| `features/user_search/presentation/widgets/user_search_card.dart` | Avatar/name/subtitle/action một hàng, dữ liệu thật, vẫn mở Public Profile |
| `features/friend_requests/presentation/screens/friend_requests_screen.dart` | Header/chip tổng pending, segment, loading/error/empty; giữ TabBarView và pagination |
| `features/friend_requests/presentation/screens/incoming_request_screen.dart` | Scope giao diện đồng bộ cho destination từ Notification; giữ kiểm tra version/actions |
| `features/friend_requests/presentation/widgets/friend_request_card.dart` | Card theo mẫu, hai nút cân đối, giữ handler/busy/error/navigation |
| `features/friend_requests/presentation/widgets/relationship_actions.dart` | Thêm compact mode cho Search và sheet; mode D2 giữ nguyên |
| `features/friend_requests/presentation/widgets/friend_response_buttons.dart` (mới) | Row Chấp nhận/Từ chối dùng chung, callback thuần presentation |
| `features/friends/presentation/screens/friends_screen.dart` | Header/count/search/state đồng bộ, giữ scroll/controller/BottomNav |
| `features/friends/presentation/widgets/friend_card.dart` | Card/token/avatar/typography; giữ UnfriendMenu và navigation |
| `shared/theme/community_theme.dart` | Bổ sung `textMutedColor` và `borderSoftColor` đúng D3 |
| `shared/widgets/community_page.dart` (mới) | Scope theme riêng cho danh sách, không thay root theme |
| `shared/widgets/community_search_field.dart` (mới) | Input và clear thống nhất, không chứa query/network logic |
| `shared/widgets/community_list_state.dart` (mới) | Loading, error/retry và empty presentation |
| `shared/widgets/community_count_chip.dart` (mới) | Chip count thật hoặc dấu —, không mặc định fake zero |
| `shared/widgets/community_segments.dart` (mới) | Hai vùng chạm bằng nhau, dùng TabController hiện có |
| `mobile/test/friend_request_test.dart` | Chỉ cập nhật nhãn tab theo D3; giữ các assertion mutation/empty |
| `mobile/test/d3_people_layout_test.dart` (mới) | 54 tests về ba độ rộng, text scale, state, count, busy và geometry |
| `mobile/test/support/community_test_font.dart` (mới) | Nạp Roboto SDK cho widget tests, tránh Ahem tạo overflow giả |

Các đường dẫn feature/shared trong bảng bắt đầu tại `mobile/lib/`. Có thêm [ADR 0020](../decisions/0020-d3-people-presentation.md), báo cáo này và evidence dưới `assets/d3/`.

## Tái sử dụng và bảo toàn nghiệp vụ

BottomNavBar D1, CirviaWordmark/logo, PostCard, Profile D2, Auth/Settings/Notifications và các controller/repository/router đều giữ hash trước D3. Friends dùng BottomNavBar hiện có, còn Search/Requests/third-party list giữ cách mở route được push; không tạo bottom bar thứ hai.

Search giữ debounce 400ms, query 2–50 ký tự, stale-response guard, refresh và API pagination. DTO Search không có username/relationship nên không tạo username. Compact action dùng `UserSearchController.relationships` và `RelationshipActions`/FriendRequestController hiện có. Mỗi card đang hiển thị đọc relationship qua lifecycle, dùng endpoint đã có; không gọi HTTP trực tiếp hoặc fetch trong build, không sửa DTO/controller. Có thêm các GET quan hệ cần thiết khi hàng xuất hiện; không tuyên bố cải thiện tốc độ tìm kiếm.

Incoming chip dùng `incoming.total` từ metadata server, không đếm trang đang hiển thị. Trước response đầu/lỗi hiện —. Friends dùng `totalFriends`, không nhầm với matchedTotal. Backend tiếp tục quyết định quyền owner/accepted/not-blocked và tổng/list; 403/404/session/revision guards vẫn ở controller cũ. Request mutations giữ ID/version, shared busy lock, chỉ báo thành công sau server. Unfriend vẫn xác nhận trước mutation. Account switching/clear cache/JWT không đổi.

Backend chính 8888 được giữ nguyên. Runtime QA riêng của Task 20 ban đầu không chạy; đã khởi động lại MySQL 3308 bằng data directory cũ và JAR after trên 18080, xác minh schema V11 đã tồn tại, tắt Flyway và seed. Không seed thêm schema/user/post/dữ liệu mẫu; request/session/thông báo mới chỉ phát sinh từ thao tác API thật trên hai tài khoản QA. Đăng ký/mail QA không cần cho D3. Thao tác kiểm thử quan hệ chỉ trên hai tài khoản QA có sẵn, không trên database chính. API URL/manifest/pubspec/lockfile/dependencies không sửa.

## Kiểm tra thực sự đã chạy

| Lệnh/kiểm tra | Kết quả |
|---|---|
| D3-B `flutter test --no-pub ... user_search_test.dart friend_request_test.dart` | 24 passed |
| D3-B matrix mới | 37 passed; 360/393/430dp × 100/130%, mọi relationship state và busy |
| D3-C matrix mở rộng | 46 passed; Requests đến 200%, vùng chạm segment/cặp nút bằng nhau, busy không đổi size |
| D3-D focused Friends/privacy/block/Search/Requests | 91 passed |
| Full `flutter test --no-pub --reporter expanded` | **320 passed** |
| Sau refinement cursor/selection xanh: `flutter test --no-pub --reporter expanded test/d3_people_layout_test.dart` | **54 passed**, gồm assertion cursor đúng token |
| Final `flutter analyze --no-pub` | **0 errors, 0 warnings, 16 info cũ**, exit 1 do info |
| Hash scope guard tự đối chiếu snapshot trước D3 | Controllers/data/router/backend/Android/pubspec và D1/D2 ngoài phạm vi không đổi |
| D3-B APK + API thật | Search ba widths, send/cancel, D2 public privacy và giữ query đều đạt |
| D3-C APK + API thật | Incoming total thật, outgoing send/cancel, Notification→IncomingRequest có action đều đạt |
| Quan hệ trên A/B thật | Reject trên B, accept từ Notification trên B, cancel dialog unfriend, confirm unfriend/khôi phục tổng, third-party list, block/restricted/unblock đều đạt |
| Lượt native bổ sung | Phân trang đến footer cuối, keyboard Android, +/Back/Home đều đạt |
| APK chính | Build debug x64 thành công; entrypoint chính, API 8888, renderer mặc định |

Logs đầy đủ local ignored: `mobile/build/d3-b-tests.log`, `d3-b-layout.log`, `d3-c-layout.log`, `d3-d-tests.log`, `d3-tests-final.log`, `d3-analyze-final.log`. Các lần đầu test có lỗi cú pháp fixture/cách đo intrinsic Tab thay vì vùng chạm và sai số double; đã sửa test, giữ assertion nghiệp vụ/overflow và không đổi guard/rule. Không tạo snapshot golden để vượt kiểm tra.

## Ảnh và đối chiếu cạnh nhau

| Màn | Trước D3 | Sau D3 |
|---|---|---|
| Search 360 (legacy trước) | [Trước](assets/d3/legacy-before-search-360.png) | [Sau](assets/d3/d-search-360.png) |
| Search 393 (legacy trước) | [Trước](assets/d3/legacy-before-search-393.png) | [Sau](assets/d3/d-search-393.png) |
| Search 430 (legacy trước) | [Trước](assets/d3/legacy-before-search-430.png) | [Sau](assets/d3/d-search-430.png) |
| Requests nhận 360 | [Trước](assets/d3/legacy-before-received-360.png) | [Sau](assets/d3/d-received-360.png) |
| Requests nhận 393 / 430 | [Legacy trước](assets/d3/legacy-before-received-430.png) | [393](assets/d3/d-received-393.png), [430](assets/d3/d-received-430.png) |
| Requests gửi thật | [Empty trước](assets/d3/legacy-before-sent-empty-430.png) | [360](assets/d3/d-sent-360.png), [393](assets/d3/d-sent-393.png), [430](assets/d3/d-sent-430.png) |
| Friends 360 / 393 / 430 | [360 trước](assets/d3/legacy-before-friends-360.png), [430 trước](assets/d3/legacy-before-friends-430.png) | [360](assets/d3/d-friends-360.png), [393](assets/d3/d-friends-393.png), [430](assets/d3/d-friends-430.png) |
| Destination từ Notification | — | [Card có action](assets/d3/legacy-c-notification-destination-430.png) |
| Chữ native 130% | — | [Friends](assets/d3/d-friends-130-430.png), [Requests](assets/d3/d-received-130-430.png) |
| Keyboard Android thật | — | [Friends](assets/d3/d-friends-keyboard-430.png) |
| Third-party Friends | — | [Danh sách được phép](assets/d3/d-friends-public-430.png) |

| Chi tiết mẫu | Tham chiếu | Flutter / nhận xét |
|---|---|---|
| Search: heading/input/section/card dọc | [HTML 360](assets/d3/reference-search-360.png), [430](assets/d3/reference-search-430.png) | [Native 360](assets/d3/d-search-360.png); đúng hierarchy, màu và card một cột |
| Search: filled Kết bạn / pale Bạn bè | Cùng ảnh Search mẫu | Action thật, nút cơ sở 44dp; rộng 80dp ở trạng thái ngắn để giữ touch target, pending có thêm chỗ cho nhãn |
| Requests: chip + selected-white segment | [HTML 360](assets/d3/reference-addfriends-360.png), [430](assets/d3/reference-addfriends-430.png) | [Native 360](assets/d3/d-received-360.png); count thật thay cho ví dụ 2 |
| Accept/reject đối xứng | Cùng ảnh Requests mẫu | Expanded bằng nhau, gap 8dp, 48dp, cùng baseline; không dịch khi busy |
| Avatar | Mẫu dùng icon người | Tái sử dụng ảnh/fallback chữ cái hiện có, màu xanh; không giả ảnh người dùng |
| Navigation/typography | Preview HTML không có shell Android đầy đủ | Giữ Back/các shortcut hiện có; tiêu đề Search có thể xuống hai dòng tại 360dp. Roboto Android thay font browser; không tuyên bố khớp 100% pixel |

AVD thực tế là Medium_Phone_API_37.0 x64, physical 1080×2400 và density gốc 420. Loạt đầu đã nhầm quy đổi theo density 480 của lượt D2; các ảnh đó được giữ nguyên với prefix legacy, không dùng làm bằng chứng chính xác dp vì chưa ghi density ở từng lượt. Ảnh bàn giao `d-*` được chụp lại với density QA 480 và physical width 1080/1179/1290 để đúng 360/393/430dp; mỗi lượt đặt viewport trước khi mở app rồi khôi phục density 420 và resolution gốc. [Hiệu chỉnh viewport](assets/d3/viewport-correction.json), [capture 360](assets/d3/viewport-static360.json), [393](assets/d3/viewport-static393.json) và [430](assets/d3/viewport-static430.json) ghi rõ cấu hình. Các tài khoản/tên Performance và dữ liệu card là bản ghi QA thật của Task 20. Không hardcode tên/count/state đó trong app. Không có capture form password/OTP/token.

## Giới hạn và phần còn lại

Trong QA khi đổi độ rộng, emulator có một lần `SIGSEGV` ở thread `1.raster` làm mất VM. Không có thay đổi Flutter engine/dependency/Android config để né lỗi trong app. Đã thử software-rendering flags riêng cho process QA, nhưng không dùng làm bằng chứng chốt. Sau reboot emulator, các lượt cuối dùng renderer mặc định, đặt viewport trước khi khởi động app và giữ cố định trong mỗi lượt. [Ghi nhận lỗi](assets/d3/emulator-raster-issue.json). Không dùng lượt này để kết luận FPS hay hiệu năng phần cứng.

Không có thiết bị Android vật lý. Avatar trong dữ liệu capture là fallback, còn ảnh thật dùng đường render hiện có; long name/bio/empty/error và quyền bị thu hồi được kiểm tra bằng widget/controller tests. Không có mẫu Friends List riêng ngoài đặc tả D3 nên màn này bám token và component chung. Giữ các khác biệt có chủ ý về touch target, font/shell và dữ liệu thật; cần owner review ảnh cuối, không tuyên bố 100% pixel match.

## APK và diff

APK chính: `mobile/build/d3-cirvia-debug.apk`, 74.731.975 bytes, SHA256 `E3B19E69D46E1F312A7AA1FA97DDFD220C11B58526B3ADC69D3C3EFC45BB3B7D`. Đây là APK debug cho emulator x64 (`lib/x86_64/libflutter.so`), chưa phải APK ARM để phân phối điện thoại. [Metadata](assets/d3/apk.json) xác nhận HTML tham chiếu không nằm trong APK.

Đã cài APK chính bằng install `-r`; hash APK trên emulator khớp artifact, MainActivity đang foreground và backend 8888 health UP. Đã trả thiết bị về physical 1080×2400, density 420, font scale 1.0 và setting IME gốc 0. [Bằng chứng cài đặt](assets/d3/install.json). Không áp dụng flags renderer QA cho app chính.

Đối chiếu snapshot local trước D3: **18 file Dart implementation/test, +1323 / −547 dòng**, không gộp diff Task 7–20/D1/D2 đã có trước. [Diff riêng D3](assets/d3/diff-summary.txt), [hash source cuối](assets/d3/source-final.json), [365 file được giữ nguyên](assets/d3/scope-check.json). Hai tài liệu D3 và evidence là phần thêm mới ngoài thống kê Dart. Đây là audit phạm vi local, không thay thế một baseline CI được tin cậy.

Hồi quy native được chia nhiều lượt. Script quan hệ đã hoàn tất các assertion mutation/quyền, sau đó kẹt ở `scrollIntoView` của driver trên danh sách lazy; đã dừng process QA và lưu nguyên kết quả chưa hoàn tất ở [raw relationship run](assets/d3/relationship-native-checks.json). Lượt [bổ sung](assets/d3/finish-checks.json) dùng swipe Android hữu hạn, hoàn tất phân trang và các bước cuối; không sửa mã app để vượt harness. Khi kiểm tra keyboard, tạm bật hiển thị IME cùng bàn phím vật lý của emulator, rồi khôi phục setting ban đầu. Các ảnh keyboard cuối là native `screencap`, không phải dựng ảnh.
Các ảnh nhận/gửi/Friends/Search bàn giao cuối cùng đã được chụp lại ở đúng 360/393/430dp; hai lượt 393/430 còn xác minh tọa độ logic của ô tìm kiếm từ FlutterDriver. Không dùng ảnh legacy làm bằng chứng kích thước. Lượt thử font native lớn và keyboard cuối ở 430dp; widget tests kiểm tra chữ lớn tại cả ba độ rộng.

[Tổng hợp acceptance native](assets/d3/native-summary.json) giữ rõ kết quả từng lượt: assertion quan hệ đã đạt, raw harness bị gián đoạn ở scroll, lượt bổ sung hoàn tất và ba viewport chụp lại đều đạt. Không đổi trạng thái raw run bị gián đoạn thành pass. Build còn các cảnh báo phiên bản công cụ Gradle/Kotlin đã có; không nâng dependency trong task UI.
