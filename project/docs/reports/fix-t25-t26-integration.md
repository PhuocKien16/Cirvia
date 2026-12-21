# FIX-T25-T26 — audit, sửa lỗi độc lập và dependency approval

Ngày 18/11/2026. **PARTIAL: đã audit cả DB/runtime/source, sửa đường đọc visibility hiện hữu và chạy kiểm tra
Backend/Web/Flutter; AI history và moderation/appeals integration chưa thể hoàn tất trước khi duyệt schema/API.**

## 1. Nguyên nhân từng blocker

| Blocker | Nguyên nhân đã xác minh | Phân loại |
|---|---|---|
| `/moderation` luôn báo chưa sẵn sàng | ModerationView chỉ là trang trạng thái, không có repository gọi list/detail. Source controller/service/OpenAPI production và runtime đều chưa có ADMIN moderation read API | Chưa triển khai; không phải page API rỗng |
| Không có lịch sử AI trong DB | Engine chỉ cache `IN_MEMORY_ONLY` 512 entries/TTL 1h, không JPA/JDBC history repository. JDBC metadata xác nhận moderation_jobs/moderation_analyses không tồn tại | Thiếu persistence/schema |
| AI không được chứng minh đang chạy thật | Có afterCommit hooks nhưng default enabled=false; key trong `.env.example` trống, shell/User/Machine không có key; file example không tự load. Không có runtime-status API để đọc effective JVM config | Cấu hình chưa xác minh/bật đúng, không gộp với empty data |
| Risk Score không xuất hiện | Không có history API; numeric ranking còn disabled/unconfigured nên riskPriorityScore hợp lệ là null. Priority từ flags vẫn có trong cache nếu scan hoàn tất | Thiếu data contract + chưa cấu hình scoring, không tự gán 0 |
| Flutter không nhận moderation notice/reason | API/model/inbox hiện chỉ FRIEND_REQUEST/FRIEND_ACCEPTED. Không persisted enforcement decision/public reason/time/content notice | Thiếu API/schema |
| Không submit/theo dõi appeal | Appeals chỉ README và policy thuần; không controller, DTO HTTP, repository hoặc bảng appeal/event | Chưa triển khai; không phải lỗi UI form |
| Visibility parent còn hở | Public comment rows/count chỉ kiểm tra own visibility; published reply dưới root HIDDEN có thể xuất hiện. deletedAt guard chưa nhất quán ở profile và comments | Lỗi đã sửa trong source/test của FIX này |
| Full enforcement/media privacy chưa nghiệm thu | Chưa có HIDE/RESTORE transaction; static `/uploads/**` vẫn public, chưa có policy theo reference/parent | Còn contract/media gate T26A |

Không nói T25A–T26C đã hoàn tất end-to-end: các báo cáo cũ đã ghi PARTIAL/BLOCKED. Không đổi placeholder thành số
liệu giả hoặc dùng Reports/friend notifications thay kết quả AI. Không kết luận thiếu API chỉ từ tên task hoặc
HTTP 404; đã kiểm tra controller annotations, service/data layer và cả hai OpenAPI source/runtime.

## 2. DB và cấu hình thực tế

Đã dùng Java/JDBC connector có sẵn, đọc cấu hình DB từ Run Configuration IDE, chỉ cho phép target local cirvia;
connection readOnly, SELECT metadata/history, rollback rồi đóng. Không đọc text/profile người dùng thật, không
ALTER/CREATE/UPDATE/DELETE, không khởi chạy Flyway hoặc Spring Boot vào DB dev để tạo dữ liệu.

- Server version: **5.5.5-10.11.16-MariaDB**, MariaDB 10.11.16 tương thích MySQL qua driver hiện có.
- Flyway history **1–12 đều success**, khớp repo và vendor V6; next V13.
- Có posts, comments, reports, friend_notifications.
- Không có moderation_jobs, moderation_analyses, enforcement_cases, enforcement_decisions, content_appeals,
  content_appeal_events, content_notifications. Vì không có bảng, không tuyên bố đã SELECT được history rỗng.
- Health localhost:8888 UP/Cirvia; process Java đang chạy đã được quan sát, không restart/redeploy trong FIX.

Key audit chỉ xuất trạng thái có/không, không giá trị/prefix/length: process kiểm tra không có OPENAI_API_KEY,
User/Machine env không có; backend chỉ có `.env.example`, key trống. Run Configuration đọc được không có override
OpenAI/enabled. Không thể chứng minh mọi effective environment riêng của JVM bằng shell env nên phần runtime đó
ghi **UNVERIFIED**; status API được đề xuất để khắc phục. Không gọi OpenAI thật khi không có key hợp lệ được xác minh.
Không xin dán key vào chat hoặc tự bật feature để gửi toàn bộ nội dung đang có.

## 3. API/service thật và trạng thái tích hợp

| Method/path thật | Data/hành vi và phạm vi |
|---|---|
| POST `/api/v1/posts` | PostService save/media → moderation.contentSaved POST → afterCommit worker |
| PATCH/PUT `/api/v1/posts/{id}` | Owner/PUBLISHED edit → cùng trigger; text không đổi dùng cache hợp lệ, thay text tạo fingerprint khác |
| POST `/api/v1/posts/{postId}/comments` | CommentService save → COMMENT afterCommit, gồm reply |
| GET/DELETE comment routes | List/soft-delete có thật; **không PATCH/PUT edit comment** |
| GET `/api/v1/admin/posts`, `/{id}`, `/admin/comments` | ADMIN content list/detail/filter, không AI analysis/history hoặc enforcement reason |
| DELETE ADMIN post/comment | T23 soft-delete, không dùng thay HIDE, không có RESTORE |
| GET `/api/v1/admin/reports`, `/{id}`; PATCH `/{id}/review` | T24 states PENDING/REVIEWED/RESOLVED/DISMISSED, latest review fields; không AI history hoặc HIDE |
| GET `/api/v1/friends/notifications`, `/unread-count`; POST `/{id}/read` | Recipient-scoped friend inbox/count/read; không post/appeal decision refs |
| GET `/api/v1/posts/me` | Owner non-DELETED, có HIDDEN/visibility. Flutter hiện có label/readonly controls/cache defense |
| GET public post/feed/profile/comments/saved | Existing server visibility boundaries; phần parent/deletedAt đã sửa trong FIX này |

Không có ADMIN moderation list/detail/stats/status, enforcement HIDE/RESTORE/audit, owner decision reason,
appeal create/list/detail/review hoặc content inbox. Web T25B/T26B không có adapter ẩn nào đã gọi các path này;
Flutter repository vẫn chỉ có friend notification endpoint. Không dựng một hợp đồng mới rồi nói đó là API thật.

OpenAiModerationProvider đã có POST Moderations, config model, timeout/retry hữu hạn, 401/403/429/quota/5xx/invalid
response handling và redaction/log minimization. ModerationPolicy tách flags/raw scores với recommendation/priority;
severe override, failure không ALLOW; numeric score nullable mặc định. Source không chứa auto-enforcement.
Tests API thật trên H2 đi qua actual service/provider và HTTP stub chứng minh có outbound moderation request ở
create/edit post/create comment; **không phải bằng chứng OpenAI network/model thật đã được gọi ở dev**.

## 4. Đã sửa thành công trong source

1. Public comment list và scalar/batch count lọc cả post/comment/root: PUBLISHED, deletedAt null, parent cùng post,
   đúng one-level root. Không lộ published reply hoặc số đếm của cây có root HIDDEN/deleted.
2. Reject reply vào target HIDDEN/deletedAt và root HIDDEN/deleted sau flatten; reject malformed cross-post root.
   Post có deletedAt không nhận comment mới hoặc trả comment public dù own visibility sai lệch PUBLISHED.
3. Public profile post list/count loại deletedAt không nhất quán.
4. ADMIN vẫn xem được hidden/deleted theo T23: thêm internal ADMIN-authorized count helpers để giữ original
   own-status counts; không làm public filters thay số review mà ADMIN đã dùng.
5. Ghi bằng chứng DB và chốt numbering proposal: V13 AI, V14 enforcement/appeals. Chỉ đổi header SQL review,
   không tạo active migration, endpoint mới hoặc thay UI trước khi Backend có data.

Không thay DTO/public route, CORS/security/auth, model/publication fields, scoring/enforcement policy, W1/D1–D8.
Fix đã compile/test ở source; backend IDE đang chạy **chưa restart với fix**, không claim đã deploy.

## 5. Phê duyệt cần có để hoàn tất pipeline

[Gói duyệt thống nhất ADR 0032](../decisions/0032-fix-t25-t26-integration-approval.md) xác định đầy đủ:

- [V13 SQL review](../decisions/0028-t25a-moderation-proposal.sql): moderation_jobs + moderation_analyses.
- [V14 SQL review](../decisions/0030-t26a-enforcement-proposal.sql): enforcement cases/decisions, appeals/events,
  durable content inbox. Tổng 7 bảng mới, không đổi bảng nội dung/report/friend hiện hữu.
- Bốn GET ADMIN moderation: status, analyses list/detail, statistics, cùng scope/filter/search/paging/nullable
  scoring/error semantics; tiếp tục contract T26A owner/admin/inbox đã review, không tạo workflow trùng.
- Policy phục vụ ảnh theo quyền/reference để URL cũ không bypass HIDDEN; ảnh shared/avatar/legacy cần chốt như ADR 0030.
- Triển khai repository/services/atomic jobs/audit/inbox sau schema được duyệt; rồi mới Web KPI/list/detail/filter
  và Flutter reason/notification/appeals thật. Không khai báo proposal thành client API trước đó.

Các trạng thái nghiệm thu phải riêng: API/schema thiếu; AI disabled/key thiếu; provider failed/timeout; READY
nhưng chưa record; READY và có data. Status không lộ secret, không live-probe OpenAI mỗi page load. Stats đếm DB
toàn tập theo scope, không page length. AI advisory, report state, visibility và appeal outcome là các khái niệm riêng.

Theo Phase 4 của yêu cầu hiện tại, dừng phần schema/API cần phê duyệt tại đây. Không tự tạo bảng để mở gate,
không triển khai T27 hoặc bỏ qua database validation.

## 6. Build/test thực sự đã chạy

| Lệnh/kiểm tra | Kết quả |
|---|---|
| JDBC readonly metadata + Flyway history | **PASS**, vendor/version/table presence như trên, không DDL/DML |
| `mvn -o -Dtest=ModerationVisibilityIntegrationTest ... test` | **8 PASS**, actual MockMvc/security/JPA/H2: root hidden, counts, parent/post/deletedAt, malformed root, USER/ADMIN/anonymous |
| `mvn -o -Dtest=<14 focused classes> ... test` | **114 PASS**, 0 fail/error/skip, AI/provider/afterCommit/dedup/timeout + T22/T23/T24/enforcement policy/friend notifications |
| `mvn -o -DskipTests compile` | **PASS**, BUILD SUCCESS |
| `npm.cmd run build` | **PASS**, vue-tsc + Vite; existing chunk warning ~502.06 kB, không đổi threshold |
| `npm.cmd run test -- --run` | **79 PASS / 8 files** |
| `flutter analyze --no-pub <4 T26C files>` | **PASS**, No issues found |
| `flutter test --no-pub --concurrency=1 --reporter=expanded <13 focused files>` | **165 PASS**, hidden/cache/session, Post/Profile/Saved, notification render/navigation/retry/unread/auth |
| Full pipeline trên MySQL/OpenAI thật, moderation UI/appeal E2E | **BLOCKED**, schema/API chưa có, không key hợp lệ được xác minh |
| Android/Gradle/emulator/flutter run/build/clean | **NOT RUN**, original mobile/build giữ nguyên |

Tổng **366 tests PASS** (Backend 122, Web 79, Flutter 165). Chỉ fixtures trong automated tests/H2/HTTP stub;
không có mock runtime, fake analytics, seed hoặc mutation MySQL dev để nghiệm thu.

14 Backend regression classes: OpenAiModerationProviderTest, ModerationPolicyTest, ModerationEngineTest,
AutomaticModerationIntegrationTest, ModerationDisabledApiTest, EnforcementPolicyTest, AppealPolicyTest,
AdminContentIntegrationTest, AdminReportReviewIntegrationTest, FriendNotificationIntegrationTest,
PostEditDeleteSecurityTest, CommentReplyDeleteSecurityTest, AdminUserManagementIntegrationTest, AuthFlowTest.

Maven dùng runner 3.9.16/JDK 17 hiện có, offline, args bổ sung tmp/Surefire/media trên
`backend/target/fix-t25-t26`, CIRVIA_MODERATION_ENABLED=false cho default contexts; test automatic provider có
override riêng + HTTP stub. Không đổi POM/dependency/test expectations. Không chạy toàn bộ backend suite.
Flutter SDK 3.47.9/Dart 3.13.7, gọi existing snapshot runner trong isolated test project
`backend/target/t26c/flutter-test-project`, args --no-version-check/--suppress-analytics/--no-pub; TMP/TEMP/APPDATA
của task ở E. Existing dependency cache C chỉ được đọc, không chuyển task cache sang C. Web esbuild và Flutter
SDK lock dùng cơ chế cấp quyền môi trường đã có. Không có unresolved build/test failure trong lượt cuối.

## 7. Kiểm thử một post + một comment sau khi gate được mở

Các bước sau **chưa chạy trên MySQL dev**; dùng tài khoản/fixture được chủ dự án cho phép sau khi schema/API thật
đã triển khai, không dùng proposal URL trước đó:

1. Backup/preflight, apply V13/V14 đã duyệt, deploy Backend/API. Cấu hình OPENAI_API_KEY qua secret/env backend,
   CIRVIA_MODERATION_ENABLED=true và model; giữ observe-only. Không đặt key vào VITE/Dart/Git/log. Kiểm tra ADMIN
   status: schema ready/key configured/enabled, USER/anonymous không đọc được records ADMIN.
2. USER POST `/api/v1/posts` với một câu tiếng Việt an toàn, không PII. Ghi ID response, chờ afterCommit worker;
   đối chiếu job + persisted analysis và ADMIN list/detail theo targetId. Check provider/model/requestId, flags,
   priority/reason/version/time. Row lỗi phải có FAILED/UNAVAILABLE và safe code, không ALLOW giả.
3. USER POST `/api/v1/posts/{postId}/comments` một bình luận an toàn. Đối chiếu targetType COMMENT/id, persisted
   record, KPI/filter và Web detail. Đây là một lượt E2E gồm hai content targets; không loop/rescan toàn database.
4. PUT cùng text post sau trim trong validity window không tạo request AI lặp. Đổi text chỉ khi cần thêm một case
   được phép để xác minh fingerprint mới. Comment edit chưa hỗ trợ nên không gọi endpoint giả.
5. ADMIN manual HIDE có reason/command key/version; public detail/comments/feed/profile/saved và media phải chặn
   đúng quyền, owner reason/notice dùng owner API riêng. USER submit appeal một lần; replay/duplicate theo server,
   ADMIN accept/reject → owner status/inbox refresh. Accept không auto-restore theo policy hiện tại; RESTORE là
   command riêng, không client-side unhide. Không tự review Report hoặc tạo event từ AI flag.

Nếu không có key hợp lệ: chỉ test cấu hình/status/local provider error branch, không gọi OpenAI vô ích. Nếu status
READY nhưng list empty: ghi empty data, không kết luận schema/key lỗi. Nếu timeout: giữ row error + retry policy,
post/comment request không crash. Không claim lời gọi OpenAI thật đã thành công từ HTTP-stub tests.

## 8. File và preservation

4 source files sửa: CommentRepository.java, CommentService.java, PostRepository.java, AdminPostService.java.
1 test mới: `backend/src/test/java/vn/cirvia/moderation/ModerationVisibilityIntegrationTest.java`.
2 proposal SQL sửa header: `0028-t25a-moderation-proposal.sql`, `0030-t26a-enforcement-proposal.sql`.
2 tài liệu mới: ADR 0032 và báo cáo này. **Tổng 9 paths: 6 modified + 3 added so baseline đầu FIX.**

Baseline 1.798 files và Git status trước/sau ở `backend/target/fix-t25-t26`; kiểm tra hashes/whitespace/links và
inventory 175 file mobile/build. Không stage/commit/push/reset/clean, không ghi đè preexisting changes. Flutter
và Web source không đổi trong FIX; W1/D1–D8/T26C và auth/CI/guards/contracts/active Flyway giữ nguyên.

Evidence ignored: database-read-audit.log, key-config-audit.json, runtime-api-audit.json, visibility-tests.log,
backend-regression.log/backend-compile.log, web-build.log/web-tests.log, flutter-analyze.log/flutter-tests.log,
source-baseline.json/source-changes.json, git-status-before.txt/git-status-after.txt, verification-summary.json.
Không lưu key/password/body user vào các evidence này. Không fake history hoặc tự áp SQL review để báo hoàn tất.
