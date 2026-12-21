# T26C — Flutter moderation notifications, hidden content và appeals

Ngày 18/11/2026. **T26C PARTIAL: hoàn tất phần bài ẩn/cache theo API hiện có; notification moderation,
owner decision reason và appeals BLOCKED do thiếu contract Backend.** Không báo đã nhận notification kiểm duyệt
hoặc đã submit appeal thật.

## Endpoint → screen đã audit

Health dev localhost:8888 UP/Cirvia, OpenAPI runtime không có moderation/appeal/enforcement path; chỉ có ba path
friend notifications. Source và runtime được đối chiếu, không suy ra API từ các task trước hoặc SQL proposal.

| Endpoint thật | DTO/trạng thái/quyền | Flutter đang dùng |
|---|---|---|
| GET `/api/v1/friends/notifications?page=0&size=20` | Page<FriendNotificationDto>, size 1–50; recipient từ principal. id/type/actor/requestId/requestVersion/actionable/createdAt/readAt | NotificationsScreen qua FriendNotificationController/ApiRepository |
| GET `/api/v1/friends/notifications/unread-count` | unreadCount toàn inbox được phép | NotificationBell và count chip |
| POST `/api/v1/friends/notifications/{id}/read` | 204, recipient-scoped/idempotent, missing/khác recipient 404 | Controller chờ success rồi refresh list/count; không mark-read lạc quan |
| GET `/api/v1/posts/me?page=0&size=10` | Own non-DELETED, gồm HIDDEN; PostResponseDto.visibility | ProfileController/getMyPostsPaginated → own Profile cards |
| GET `/api/v1/posts` | PUBLISHED/deletedAt guard tại feed query | Feed/PostController, reload theo server |
| GET `/api/v1/users/{id}/posts` | Public profile post list chỉ PUBLISHED theo source | ProfileApiRepository khi xem người khác |
| GET `/api/v1/posts/{id}` | PUBLISHED; hidden/deleted/block có thể 403/404 theo boundary | PostDetailScreen; không owner-hidden detail bypass |
| PATCH/PUT `/api/v1/posts/{id}` | Chỉ owner, PUBLISHED; hidden trả not found, không tự publish | Edit hiện hữu; không thêm hidden edit control |
| DELETE `/api/v1/posts/{id}` | Owner PUBLISHED soft-delete; hidden không hỗ trợ | Giữ existing delete flow cho published |
| GET/POST `/api/v1/posts/{postId}/comments` | Public available post, comment DTO không visibility/reason/decision; reply một cấp hiện hữu | InlinePostDiscussion/CommentController; không owner-hidden comment API |

Notification types thật chỉ FRIEND_REQUEST và FRIEND_ACCEPTED. Tap đi `/friend-requests`, `/incoming-request`
với request/version hoặc `/public-profile` theo actor sau mark-read success. Không deep-link post/appeal field.
NotificationsScreen refresh/pull-to-refresh và polling 30 giây chỉ khi active + route visible; không push/background
scheduling mới. Tab Chưa đọc hiện có chỉ lọc các trang đã tải và ghi đúng giới hạn, không đổi unread aggregate.

ApiClient gửi Bearer từ session hiện có, ApiException giữ status/code/message. 401 theo invalid-session flow;
legacy 403 được probe `/auth/me` trước khi kết luận session hỏng. SessionManager/DI đã clear cache khi đổi tài khoản;
không đổi auth/token storage, không log credentials. Mobile AppConfig vẫn dùng API_BASE_URL/DATA_MODE hiện hữu.
Default API_BASE_URL trong source còn `10.0.2.2:8080`; emulator dùng backend 8888 cần cấu hình dart-define hiện có,
không hardcode host mới trong widget hoặc tự chạy/rebuild emulator để đổi port trong T26C.

## Phần đã tích hợp thật

### Bài ẩn trong hồ sơ chính chủ

Visibility/isHidden và mapping API đã tồn tại trước task; không tự đổi data model. Thay notice trong PostCardWidget
bằng nhãn “Đã ẩn” và giải thích “Bài viết không hiển thị công khai. Hiện chưa thể chỉnh sửa bài viết đang bị ẩn.”
Dùng CommunityTheme Electric Blue/tokens và icon có nhãn; không dùng text chỉ màu cam hoặc khẳng định chỉ chủ
nhìn thấy khi ADMIN vẫn có review access. Không thêm trạng thái “đang xem xét” vì Backend chưa trả trạng thái đó.

HIDDEN card của chủ vẫn có own text/media được owner list cho phép, không mở public detail và không render
thanh like/comment/save/share. Giữ menu copy của chủ; không fake edit/delete/appeal. HIDDEN snapshot của non-owner
hoặc viewer chưa có identity chỉ hiện unavailable, không author/text/image/counters. PUBLISHED layout/actions giữ nguyên.

Chưa có safe reason/time/moderation decision trong DTO; không suy ra từ createdAt hay AI flags. Chưa có own hidden
comment/detail endpoint; chủ hiện xem bài HIDDEN inline trên hồ sơ, không giả rằng GET public detail hỗ trợ quyền đó.

### Cache và từ chối truy cập

- Feed 401/403/404 bỏ rows cũ, reset paging cho retry. Network/5xx không chứng minh mất quyền nên giữ snapshot
  thành công gần nhất và error hiện hữu.
- Detail hoặc like/unlike 401/403/404 loại target khỏi feed/Saved cache, đánh dấu unavailable theo session,
  hủy hiệu lực feed/detail reads cũ. Không rollback nội dung vừa bị từ chối trở lại feed do optimistic like thất bại.
- Detail sequence theo từng post: response đảo thứ tự không thay denial mới bằng success cũ hoặc thay authorized
  success mới bằng denial cũ. Hai post khác nhau không bị hủy lẫn nhau; old-account response không ảnh hưởng account mới.
- PostDetailScreen nghe controller, đóng card/discussion ngay khi target unavailable từ thao tác like, ngoài guard
  GET detail/block/session đã có. Fresh authorized response có thể reconcile lại; không tự mutate visibility/unhide.

Đây là phòng vệ client trên phản hồi thật/visibility thật, không thay authorization Backend. Parent query/count,
media URL public và enforcement transaction vẫn là phần server còn thiếu trong T26A; không tuyên bố Flutter đã
chặn direct `/uploads/**` hoặc thu hồi dữ liệu đã tải ra ngoài ứng dụng.

## Phần bị chặn và đề xuất tối thiểu

| Yêu cầu T26C | Trạng thái | Contract còn thiếu |
|---|---|---|
| Notification moderation | **BLOCKED** | Durable recipient inbox types content-hidden/restored/appeal-result, safe summary/ref/time/readAt, paging/count/read; friend DTO không có các field này |
| Owner hidden post label | **IMPLEMENTED** trong own profile/cards | Dùng visibility HIDDEN của `/posts/me`; không cần endpoint giả |
| Public denied target/cache | **IMPLEMENTED** phía client | 401/403/404 và stale response guards; server security/media vẫn cần hoàn tất riêng |
| Owner reason/time/decision detail | **BLOCKED** | Public reason/time, stable decision ID và owner-scoped content/detail/eligibility |
| Hidden edit | **UNSUPPORTED**, UI giải thích | Current update chỉ PUBLISHED; không hứa sửa là khôi phục |
| Hidden comment view | **BLOCKED** | Owner comment visibility/reason/decision DTO và quyền đọc; public CommentResponseDto không có |
| Appeal submit/dedup/validation/status/result | **BLOCKED** | Concrete persisted enforcement decision, owner eligibility/existing-appeal, create/list/detail/status and safe reviewed result |
| Admin restore → mobile refresh | **PARTIAL** | Existing refresh đọc snapshot server; chưa có RESTORE API/notice để kiểm thử sự kiện enforcement thật |

Đề xuất dùng tiếp [ADR 0030](../decisions/0030-t26a-enforcement-proposal.md): owner decision projection, durable
content inbox và owner appeals. Các path `/notifications/content`, `/me/enforcement-decisions`,
`/enforcement-decisions/{id}/appeals`, `/me/appeals` chỉ **PROPOSED**, chưa gọi hoặc khai báo thành repository Flutter.
Không backend/Flyway/MySQL mutation. Không đưa ADMIN/reporter identity, privateNote hoặc AI scores vào owner DTO.

## File thay đổi so với đầu T26C

3 file hiện có:

1. `mobile/lib/features/posts/presentation/controllers/post_controller.dart` — typed denial, cache/read generation,
   unavailable marker; chỉ gọi repository đã inject.
2. `mobile/lib/features/posts/presentation/widgets/post_card_widget.dart` — HIDDEN owner notice/control/read barrier.
3. `mobile/lib/features/posts/presentation/screens/post_detail_screen.dart` — subscribe/unsubscribe controller,
   giữ unavailable body khi access bị từ chối từ action.

3 file mới:

1. `mobile/test/t26c_hidden_content_test.dart` — fakes/mock HTTP chỉ trong tests.
2. `project/docs/decisions/0031-t26c-hidden-content-client.md` — tác động cache/visibility/contract và test isolation.
3. `project/docs/reports/t26c-flutter-notifications-appeals.md`.

Đã đọc root/mobile AGENTS, README/ARCHITECTURE/CHANGE-POLICY; Notifications repo/model/controller/screen/card,
Post model/DTO/mapper/repository/controller/card/interaction/detail, Profile controller/screen, Saved controller,
API exception/client/session/route/base config và focused tests; Backend Post/Comment/public/owner controllers/
services/DTO, friend notifications DTO/controller/schema, enforcement/appeals status, OpenAPI runtime/source và
T26A/T26B reports/proposals. Đọc phần Flutter SDK local liên quan test/config/build directory để không tạo Android build.

## Kiểm tra thực sự đã chạy

Flutter SDK **3.47.9**, Dart **3.13.7** đã có trên D; không nâng dependency/Pubspec. Lệnh kiểm tra chạy trong
test project riêng trên E, dùng source mobile thật qua junction lib; không tạo app build giả hoặc đổi source package.

| Lệnh / kiểm tra | Kết quả |
|---|---|
| `dart format` đúng 4 file Dart nêu trên | **PASS**, lượt cuối 0 file cần đổi |
| `flutter analyze --no-pub <4 file absolute paths>` | **PASS**, No issues found |
| `flutter test --no-pub --concurrency=1 --reporter=expanded <mobile/test/t26c_hidden_content_test.dart>` | **22 PASS**, mapping API, denied cache/like, race/session, hidden owner/non-owner, missing content, restored snapshot, 360px text scale 1/2 |
| `flutter test --no-pub --concurrency=1 --reporter=expanded <12 file hồi quy dưới đây>` | **143 PASS**, Post/Profile/Saved/Notification/Session/Auth liên quan |
| GET health/OpenAPI localhost 8888 | **PASS**, owner posts có, notification chỉ friendship, moderation/appeals/enforcement API không có |
| Actual moderation notification/appeal/server restore E2E | **BLOCKED**, không API; không seed/mutate MySQL để giả nghiệm thu |
| Emulator/Android/Gradle/full app build | **NOT RUN**; không flutter run/build/clean |

**Tổng 165 Flutter tests PASS = 22 mới + 143 hồi quy**, không phải tests của appeal workflow chưa có. Notification
render/navigation/loading/retry/unread và expired/session behavior được kiểm tra bằng test fixtures hiện có;
HTTP mapping mới dùng actual ApiClient/PostApiRepository với HTTP MockClient, không phải call Backend với user thật.

12 regression files: `post_controller_test.dart`, `post_mapper_test.dart`, `d5_post_detail_test.dart`,
`post_card_layout_test.dart`, `profile_controller_test.dart`, `profile_layout_test.dart`, `saved_posts_test.dart`,
`friend_notification_test.dart`, `notification_center_test.dart`, `d4_notification_ui_test.dart`,
`session_cache_test.dart`, `auth_session_test.dart`. Không chạy toàn bộ mobile suite hoặc Web Admin/backend build.

Runner thực tế để không gọi wrapper/Android build, từ `backend/target/t26c/flutter-test-project`:

```powershell
& 'D:/development/flutter/bin/cache/dart-sdk/bin/dart.exe' `
  'D:/development/flutter/bin/cache/flutter_tools.snapshot' `
  --no-version-check --suppress-analytics analyze --no-pub <absolute-Dart-paths>
& 'D:/development/flutter/bin/cache/dart-sdk/bin/dart.exe' `
  'D:/development/flutter/bin/cache/flutter_tools.snapshot' `
  --no-version-check --suppress-analytics test --no-pub --concurrency=1 --reporter=expanded <absolute-test-paths>
```

`TMP/TEMP=backend/target/t26c/tmp`, `APPDATA=backend/target/t26c/tool-config`, CI và analytics suppression chỉ cho
process kiểm tra. Test kernel/assets/.dart_tool nằm trong test project E. Packages cache có sẵn ở C được đọc theo
package config, không chuyển cache mới sang C hoặc thay package_config của ứng dụng để né kiểm tra.

Lỗi tooling ban đầu: formatter đã format nhưng bước telemetry bị từ chối tại C; đã chạy lại với APPDATA trên E
và exit 0. Flutter SDK lockfile D bị sandbox chặn, chạy test qua cơ chế cấp quyền môi trường; không dùng việc đó
để ghi MySQL hay build Android. Test project ban đầu bị Flutter rewrite root package làm mất đường dẫn lib;
đã sửa bằng junction tới source thật, không sửa fixture/expected để cho pass. Hai analyzer info do if thiếu braces
trong code mới đã sửa, analyzer cuối không còn issue. Không còn test/analyzer failure trong lượt cuối.

## Preservation và giới hạn

Baseline đầu task 1.795 source files, Git status lưu trước/sau, scoped SHA-256/whitespace/docs links được kiểm tra.
Không coi toàn bộ git diff vốn có là T26C, không reset/clean/stage/commit/push. Không sửa rule/guard hoặc snapshots.
Không đổi model/DTO/repository/core/auth/router/Pubspec/lockfile/Android config, Flutter notification hiện hữu,
Backend/SQL/Flyway/MySQL, Web Admin/T26B hoặc AI observe-only/scoring của T25A/T25B.

Trước task mobile/build đã tồn tại với 175 file; kiểm tra inventory size/mtime trước/sau xác nhận giữ nguyên,
không xóa hoặc tái tạo thư mục này. E đầu lượt kiểm tra còn khoảng 13,47 GB; dùng test artifacts nhỏ trên E,
không dọn dữ liệu cũ/SDK/uploads/MySQL hoặc chuyển profile/cache sang C. Không chạy emulator, không ảnh screenshot
emulator, không claim live user/ADMIN enforcement E2E.

Evidence Git ignored ở `backend/target/t26c`: format.log, analyze.log, focused-tests.log, regression-tests.log,
runtime-contract-audit.json, source-baseline.json/source-changes.json, mobile-build-before.json/mobile-build-check.json,
git-status-before.txt/git-status-after.txt, verification-summary.json. SDK/config/mapping failed attempts được
phân biệt với các log cuối pass; không dùng test project hoặc mock để phục vụ app production.

**Dừng tại T26C.** Notification moderation, reason/time và appeals cần contract Backend được duyệt/triển khai
trước; không tạo endpoint hoặc kết quả giả, không bắt đầu T27.
