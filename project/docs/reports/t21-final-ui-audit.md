# T21 — Final UI Audit & Regression

Đã hoàn tất lượt audit và sửa lỗi an toàn theo [T21 gốc](../../prompts/mobile/design/t21.md) và [FAST](../../prompts/mobile/design/T21-Cirvia-Final-UI-Audit-Regression-Codex.md). **Nghiệm thu toàn bộ E2E: PARTIAL**, còn các ca MySQL có ghi dữ liệu/operator chưa xác minh. Không phát hiện P0 trong các ca đã chạy; không diễn giải các ca chưa chạy thành PASS. Không triển khai T22.

Tổng ma trận: **26 PASS · 5 FIXED · 0 FAIL · 0 BLOCKED · 7 UNVERIFIED**. Có 1 lỗi P1 và 4 lỗi P2 đã sửa; các nhóm chưa xác minh được liệt kê riêng, không được tính là đã đạt. [Tổng máy đọc](assets/t21/audit-totals.json).

## Phạm vi và môi trường

- Đọc AGENTS/root/mobile/backend, README, ARCHITECTURE, CHANGE-POLICY, D1–D8/D6A và các tham chiếu có sẵn. T21 gốc được người dùng bổ sung tại `t21.md`; FAST chỉ điều chỉnh quy trình.
- Pixel_10_Pro / emulator-5554; app thường `vn.cirvia.cirvia_mobile`, API `http://10.0.2.2:8888/api/v1`, Spring Boot/MySQL thật. Người dùng tự đăng nhập; không đọc email/password/OTP/token. [Health](assets/t21/services.json).
- Kiểm tra server tự động dùng H2 trong RAM, Flyway false và test mailer; không coi đó là bằng chứng Gmail/MySQL E2E. Native dùng dữ liệu có sẵn, không seed/mock vào app, không gửi API tạo/sửa/xóa nội dung hay quan hệ. Draft kiểm tra chỉ ở client và đã hủy.
- SQL duy nhất là transaction READ ONLY: V1–V12 success, hiện có một bài nhiều ảnh. [Lịch sử](assets/t21/mysql-readonly-history.tsv). Không chạy migration, SQL ghi, đổi schema/API/auth/dependency hoặc Flutter clean/Gradle build. Hoạt động đăng nhập của người dùng vẫn có thể cập nhật phiên theo cơ chế sẵn có.
- [Scope proof](assets/t21/scope-proof.json): 659 file baseline, chỉ 4 file UI đổi; auth/controller/router/backend/contracts/logo/manifests giữ hash. Giữ các thay đổi trước T21. Hot reload đã áp dụng lên app đang chạy; **không đóng gói APK mới**, cold launch từ APK cũ không phải bằng chứng bản source mới. [Khôi phục emulator](assets/t21/device-restored.json).

## Ma trận nghiệm thu

PASS giới hạn ở lớp bằng chứng ghi trong từng hàng. FIXED có lỗi tái hiện và kiểm tra lại. FAIL = đã kiểm tra nhưng không đạt; BLOCKED = thiếu điều kiện; UNVERIFIED = chưa kiểm chứng. Các ca tự động dùng fixture chỉ nằm trong test.

| Area | Scenario | Result | Evidence | Notes |
| --- | --- | --- | --- | --- |
| T21 | Đối chiếu bản gốc, D1–D8/D6A, FAST | PASS | Prompt gốc + các brief trong design/ | Ưu tiên severity theo T21 gốc |
| Infra | API dev, emulator, V12 đã deployed | PASS | Health + SQL READ ONLY | Không migrate lại V12 |
| Auth P0 | Login đúng/sai, validation, network error | PASS | `auth_repository_test`, `AuthFlowTest`; người dùng đăng nhập native | Không lưu/đọc password |
| Auth P0 | Register OTP, mã sai/hết hạn, resend, duplicate, loading | PASS | `auth_registration_test`, `EmailOtpRegistrationIntegrationTest` | Server H2/test mailer |
| Auth P0 | Forgot/reset/change, grant một lần, thu hồi phiên | PASS | Password recovery/change tests cả Flutter/server | Không gửi Gmail trong lượt T21 |
| Security P0 | Remember, offline logout, A→B/late response, 401/403, protected routes | PASS | `auth_session_test`, `session_cache_test`, `AccountSessionSafetyIntegrationTest` | Tests kiểm tra route/caches và quyền server |
| Security live | Ẩn danh + bearer sai trên auth/posts/saved/search/friends/notifications/admin | PASS | [Auth/posts](assets/t21/live-anonymous-security.json), [social/admin](assets/t21/live-social-security.json) | 16 GET thật bị từ chối; `/users/me` không có route, loại 2 lượt đó khỏi bằng chứng |
| Auth native | Gmail OTP/reset/change, cold remember, logout/login A→B trong T21 | UNVERIFIED | Đã gửi checklist operator | Các xác nhận Task 16–20/D8 trước đây là lịch sử, không ghi lại thành kết quả mới |
| D1 | C + irvia một lần, một bell/count thật, raised plus/nav, feed/refresh | PASS | [360](assets/t21/native-feed-final-360.png), [393](assets/t21/native-feed-final-393.png), [430](assets/t21/native-feed-final-430.png); D1 tests | Width PNG thật 1080/1179/1290 tại DPR 3 |
| D1 PostCard | Thích → Bình luận → Lưu → Chia sẻ; count và active state | PASS | `post_card_layout_test`, controller tests; ảnh Feed/Saved/Detail | Native chỉ đọc state; Share/Story/Messages vẫn thông báo chưa hỗ trợ, không fake success |
| D1 Copy | Menu báo đã copy nhưng không ghi Clipboard | FIXED | `t21_post_copy_test` trước FAIL, sau 2 PASS | Ghi đúng text tiếng Việt, chỉ báo success sau platform callback, có lỗi Clipboard |
| D2 | Own/public friend, 50/50 avatar, hai stats, owner-only Saved/actions | PASS | `profile_layout_test`, server privacy tests; [Own/Saved](assets/t21/native-saved-360.png), [Public friend](assets/t21/native-public-friend-final-360.png) | Dữ liệu thật; Public không có Saved/Settings owner |
| D2 Edit | CTA/focus/avatar fallback còn mint | FIXED | `t21_edit_profile_ui_test`: trước 6 FAIL, sau 6 PASS; ảnh trước/sau dưới | Chỉ scope CommunityTheme, giữ AppBar/form/save logic |
| D2 privacy native | Public non-friend/pending/blocked, đổi A/B trên MySQL trong T21 | UNVERIFIED | H2 + Flutter privacy tests PASS | Không tự đổi quan hệ của tài khoản người dùng |
| D3 Search | Query/debounce/stale/page/retry và mở public profile | PASS | Search/client/server tests; [Search + IME](assets/t21/native-search-keyboard-360.png), ảnh Public friend | Query thật Shin; pagination/stale/error kiểm tra tự động |
| D3 Friends/Requests | Count, incoming/outgoing, list/loading, back routes | PASS | Friend tests cả client/server; [received](assets/t21/native-requests-received-360.png), [sent](assets/t21/native-requests-sent-360.png), [friends loading](assets/t21/native-friends-final-360.png) | Ảnh friends là loading với count, không giả là ảnh danh sách đã tải |
| Social native | Send/accept/reject/cancel/unfriend/block/unblock MySQL | UNVERIFIED | Server/client tests PASS; operator chưa báo | Không tự làm thay đổi quan hệ thật |
| D4 | Unread count, Tất cả/Chưa đọc, pale-blue/read, pagination/loading | PASS | D4/notification tests; [2 unread thật](assets/t21/native-notifications-unread-430.png), [all ban đầu](assets/t21/native-notifications-initial.png) | Không mark read hoặc mark-all trên tài khoản người dùng |
| D4 permissions | Mark-read, destination/stale request, cross-account ownership | PASS | `notification_center_test`, `FriendNotificationIntegrationTest` | Lớp tự động; thao tác ghi native nằm trong ca social chưa xác minh |
| D5 | Tên tác giả giữa, comments inline/empty/loading, composer IME | PASS | `d5_post_detail_test`; [Detail](assets/t21/native-detail-430.png), [IME thật 360](assets/t21/native-comment-ime-final-360.png) | Native dùng bài Shin, composer không bị bàn phím che |
| D5 threads | Reply thật một cấp, count/group/expand/collapse/block/ownership | PASS | `CommentReplyDeleteSecurityTest`, D5 + blocking tests; DTO/service hiện có parentCommentId | Backend đã hỗ trợ, không cần D5A hay tạo thread giả |
| D5 threads native | Expand/collapse thread trên MySQL trong T21 | UNVERIFIED | Không chụp native thread có replies mới trong lượt này | Không mượn ảnh D5 cũ làm bằng chứng mới |
| D5 Saved | Chỉ own Saved, real posts, đồng bộ state/cache/error | PASS | `saved_posts_test`, `SavedPostIntegrationTest`; ảnh Saved thật | Không toggle bookmark native trong lượt chỉ đọc |
| Posts P0 | Ownership/hidden/deleted, like/comment/save counts và error/double-submit | PASS | Post/comment/saved tests client/server, multi-user integration | Kiểm tra quyền quyết định tại server |
| Posts native | Upload/publish/save edit, like/comment/save rồi reload MySQL | UNVERIFIED | Operator chưa báo | Không gửi dữ liệu thử lên DB chính khi chưa chốt quyền thao tác |
| D6 | Create/Edit layout, 5 ảnh nạp đúng, untouched Back, draft/unsaved, keyboard | PASS | Composer tests; [Edit thật](assets/t21/native-edit-five-final-360.png), [Create draft + IME](assets/t21/native-create-draft-keyboard-360.png), [dialog](assets/t21/native-create-unsaved-dialog-360.png) | Không bấm Đăng bài/Lưu thay đổi; draft đã hủy |
| D6A | 0/1/5/6, legacy image_url, partial upload, ownership/cleanup | PASS | D6A Flutter + `MultiplePostImagesIntegrationTest` (7 ca) | H2 + fixture media; V12 dev đã đọc xác nhận |
| D6A UI | Shared PageView, no arrows, dots/counter, fullscreen swipe/back | PASS | [1/5](assets/t21/native-viewer-verified-1of5-360.png), [2/5](assets/t21/native-viewer-verified-2of5-360.png), [3/5](assets/t21/native-viewer-verified-3of5-360.png); D6A tests | Counter/semantics xác nhận 3/5, dot Ảnh 3 selected; Saved có 5 ảnh thật |
| D6A native zoom | Pinch zoom trên bản native T21 | UNVERIFIED | Pinch widget test PASS; người dùng đã xác nhận ở D6A trước đây | Chưa kiểm tra lại pinch native, không dùng ảnh swipe thay zoom |
| D7 | Settings/identity, change form, blocked/about/current session và version | PASS | Settings/D7 tests; [Settings](assets/t21/native-settings-360.png), [change form](assets/t21/native-change-password-360.png), [About](assets/t21/native-about-360.png) | Mục Bảo mật tài khoản có route phiên thật; không thêm row giả |
| D7 logout | Confirm → Hủy giữ phiên, secure logout xử lý local/remote | PASS | [Dialog](assets/t21/native-logout-confirm-360.png), settings/auth tests | Native chỉ Hủy; logout thực tế và A/B vẫn ở ca auth operator |
| D8 | Logo/intro giữa SafeArea, nhãn trái, password eye, OTP cells, keyboard | PASS | `d8_auth_centering_test`, `d8_auth_ui_test`, auth tests; [Login baseline T21](assets/t21/baseline-current.png) | Auth source giữ hash; ảnh 3 màn D8 trước là lịch sử, không nhận là ảnh T21 mới |
| Cross UI | Long Vietnamese/name, 360/393/430, scale 1–2, SafeArea/keyboard | PASS | D1–D8 layout tests, native Feed ba width và IME360 | Native font 200% không xác nhận áp dụng; scale lớn dựa widget tests |
| Resilience | Empty/loading/error/retry, timeout/offline, duplicate taps, back-stack | PASS | 442 baseline + 27 ca mới; auth/post/social regression | Không ép lỗi mạng lên phiên main; đã kiểm tra bằng client/server tests |
| Report palette | Flag/radio/submit/focus dùng mint | FIXED | Test màu + ảnh Android trước/sau | Dùng token CommunityTheme, không đổi report API |
| Report layout | Bình luận header tràn 44px tại 360 và 11px tại 393, font 200% | FIXED | `t21_report_ui_test`: trước 5 FAIL gồm palette, sau 19 PASS | Expanded cho title; scroll/form/actions/keyboard giữ hoạt động |
| Overlay palette | Popup menu bị tint mint dù control xanh | FIXED | [Trước](assets/t21/native-before-popup-menu-360.png), [sau](assets/t21/native-after-popup-menu-360.png), 23 menu/PostCard/D1 tests PASS | Sửa popupMenuTheme dùng surface trắng, tint transparent trong scope chung |
| Launcher | Screenshot launcher icon mới trong T21 | UNVERIFIED | Asset/icon hash giữ; D1 đã có bằng chứng lịch sử | Không chụp launcher mới, không coi asset preview là native proof |

## Lỗi và file sửa

1. **P1 Copy:** chọn “Sao chép nội dung” chỉ hiện snackbar. `PostCardWidget` chưa gọi Clipboard. Thêm SDK Clipboard async + feedback lỗi, giữ mọi callback/API khác.
2. **P2 Report palette:** hardcode AppTheme mint trong modal. Chuyển các accent/focus sang CommunityTheme.
3. **P2 Report overflow:** Row dùng title không co + Spacer + close. Dùng Expanded, cho title xuống dòng ở font lớn.
4. **P2 Edit Profile:** route form dùng theme legacy thay vì scope xanh, kéo theo CTA/gallery/focus/fallback avatar. Scope theme sẵn có; dùng lại token và giữ form/controller.
5. **P2 Popup:** surface/tint của popup còn kế thừa seed mint. Scope popup trắng/transparent để sửa mọi menu dùng CommunityTheme. Không đổi AppTheme legacy toàn cục; test D1 giữ nguyên.

Bốn file production:

- `mobile/lib/features/posts/presentation/widgets/post_card_widget.dart`
- `mobile/lib/features/reports/presentation/widgets/report_modal_bottom_sheet.dart`
- `mobile/lib/features/profile/presentation/screens/edit_profile_screen.dart`
- `mobile/lib/shared/theme/community_theme.dart`

Ba test mới: `mobile/test/t21_post_copy_test.dart`, `t21_report_ui_test.dart`, `t21_edit_profile_ui_test.dart`. Tái sử dụng PostCard, CommunityTheme, theme scope và Clipboard SDK; không dependency mới. [Hashes file đổi](assets/t21/changed-source-files.json).

## Kiểm tra đã chạy

[Lệnh cụ thể](assets/t21/commands.txt), [summary](assets/t21/test-summary.json), [25 lớp server](assets/t21/backend-results.json). Log gốc giữ trong `mobile/build/t21-tools/`.

- Một full Flutter baseline: **442 PASS**, exit 0; 35 file, auth chạy trước. Ba file T21 thêm **27 ca PASS**. Tổng ca khác nhau qua các lượt là 469; không cộng lại lượt chạy trùng.
- Consolidated affected regression: **202 PASS**. Sau chỉnh cuối: Edit Profile **6 PASS**, modal/Clipboard **21 PASS**, menu/PostCard/D1 **23 PASS**. Không chạy full suite lần hai.
- Backend: **122 ca, 119 PASS, 3 SKIPPED, 0 failures/errors**, Maven BUILD SUCCESS/exit 0; 7m28s. Ba skip là constraints riêng MySQL V6/V8/friendship; không chạy các lớp migration MySQL để vượt skip.
- Broad `flutter analyze --no-pub`: 0 errors, 0 warnings, 6 infos cũ, exit 1. Scoped cuối còn 4 infos cũ trong report modal (withOpacity/Radio); shared theme delta analyze sạch. Không báo analyzer exit 0. Một const info ngoài phạm vi vẫn còn trong post_controller_test.
- Format 7 file Dart và scoped `git diff --check`: PASS. Không đổi guard/snapshot để làm xanh tests.
- Lượt thử thay root theme làm 9 assertions D1 thất bại; đã hoàn nguyên chính sửa root đó, không sửa test D1, final regression đạt. Một lượt test mới từng lỗi import; log attempt giữ nguyên. Các lần fail trước sửa vẫn được giữ, không đổi thành PASS.

## Ảnh trước/sau và giới hạn

- Edit Profile: [trước](assets/t21/native-before-edit-profile-360.png) → [sau](assets/t21/native-after-edit-profile-360.png).
- Report: [trước](assets/t21/native-before-report-360-100.png) → [sau](assets/t21/native-after-report-360-100.png).
- Overflow font lớn: [widget trước](assets/t21/before-widget-report-360-200.png) → [widget sau](assets/t21/final-widget-report-360-200.png). Đây là fixture trong Flutter test, có hạn chế icon font; **không dùng làm bằng chứng API/native**.
- Popup: ảnh trước/sau đã liên kết trong matrix. Các ảnh native dùng phiên/dữ liệu thật. Không cam kết pixel-perfect vì nội dung và viewport khác các reference.
- Đã loại các ảnh capture trước khi transition/resize/IME hoàn tất khỏi kết luận: `attempt-*`; ảnh tên `native-detail-keyboard-*` cũ không chứng minh IME và một số sai width do capture frame cũ. Ảnh `native-comment-ime-final-360` và Create/Search IME mới đã xem xác nhận. File native font “200” chỉ ghi thao tác yêu cầu, không chứng minh actual text scale 200%. Viewer lượt đầu chưa ghi nhận chuyển ảnh; bộ `native-viewer-verified-*` riêng mới xác nhận 1→2→3.
- Hash/metadata PNG và danh sách ảnh sử dụng: [evidence index](assets/t21/evidence-index.json). Không thay ảnh attempt bằng ảnh thành công. Emulator đã về 1280×2856 / 480dpi, font 1.0 và IME preference 0; dừng Flutter attach, giữ app và backend đang chạy.

## Diff và kết luận

`git diff --stat` trên các file tracked liên quan hiện có: 2 files, +256/-352; **bao gồm các chỉnh sửa D1/D6A chưa commit trước T21**, không nhận hết các dòng đó là T21. CommunityTheme/EditProfile là file đã tồn tại nhưng còn untracked trước T21; Git stat không liệt kê chúng. Scope T21 thực tế là 4 file UI + 3 test mới + báo cáo/evidence. Không commit/push.

Không còn lỗi P0/P1 đã xác minh đang mở; 5 lỗi đã sửa và kiểm tra lại. **Chưa đề nghị coi T21 là nghiệm thu trọn vẹn để chuyển mốc sang T22** trước khi chốt nhóm E2E MySQL operator còn UNVERIFIED. V12 và reply threading đã có, không phải blocker triển khai. Lượt an toàn tiếp theo là kiểm tra ghi dữ liệu bằng các tài khoản thử nghiệm được cho phép, cùng Gmail/remember/logout A/B; không cần migration mới. Pinch/launcher/physical-device và release performance chưa được xác nhận mới trong T21. Không thực hiện Web Admin trong lượt này.
