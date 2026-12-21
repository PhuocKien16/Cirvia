# T26A — Enforcement backend: kết quả Checkpoint A

Ngày 18/11/2026. **T26A PARTIAL: policy thuần và tests hoàn tất; HTTP enforcement/audit/appeal/notification và
chặn leakage toàn hệ thống chưa tích hợp, đang chờ phê duyệt schema/contract.** Không báo T26A complete.

## Audit thực tế

- Backend Spring Boot 3.3.5, target Java 17. YAML dùng `${PORT:8080}`; đã GET health tại localhost:8888: UP/Cirvia.
  Đã đọc OpenAPI runtime: không có enforcement/appeal/hide/restore path, không API AI moderation; chỉ có ba
  path friend notifications. Không restart/deploy backend đang chạy.
- Post/Comment dùng PUBLISHED/HIDDEN/DELETED và deletedAt, không @Version. ADMIN T23 có list/detail post,
  list comment và soft-delete; chưa HIDE/RESTORE, reason hoặc decision audit. Owner /posts/me trả own non-DELETED,
  chưa có reason; public feed/profile/direct phần lớn giới hạn PUBLISHED, không nhất quán deletedAt ở mọi query.
- Comment list/count chỉ lọc own visibility; published reply dưới root HIDDEN chưa được lọc. createComment chỉ
  chặn parent DELETED, chưa chặn HIDDEN hoặc root sau flatten. Hide parent cần sửa query/read/write boundary,
  không chỉ đổi cột visibility. Đây là audit source, chưa tuyên bố có test khai thác leak API thật.
- /uploads/** đang permitAll và WebConfig static handler không kiểm tra post visibility; ảnh bằng URL cũ chưa có
  kiểm soát truy cập theo nội dung. Đã ghi rõ compatibility gate cho shared/avatar/legacy refs trong ADR.
- T24 ReportState PENDING/REVIEWED/RESOLVED/DISMISSED và reviewedBy/reviewedAt/resolutionNote là review báo cáo,
  không phải action HIDE hoặc history enforcement. Không thay Report state khi lập policy enforcement.
- T25A afterCommit tự phân tích tạo/sửa post và tạo comment, observe-only, IN_MEMORY_ONLY; T25B chỉ scaffold.
  Không dùng observationId local làm FK bền vững; chưa có sourceModerationId trong DTO đề xuất.
- Appeals hiện chỉ README. Notification hiện có bắt buộc friendship/requestVersion/actor, chỉ FRIEND_REQUEST và
  FRIEND_ACCEPTED; không tái sử dụng bằng fake friendship hoặc đổi enum/constraint của bảng đó.

Chi tiết feature/support/change/schema/risk: [ma trận tác động và API/DTO đề xuất](../decisions/0030-t26a-enforcement-proposal.md).

## Đã triển khai thật, không phụ thuộc DB

`vn.cirvia.enforcement.policy` gồm hai class không đăng ký Spring bean:

1. EnforcementPolicy tạo immutable plan HIDE/RESTORE theo enum visibility đang có. Yêu cầu actor ACTIVE ADMIN,
   reason nonblank sau strip, tối đa 1000 UTF-16 code units, expectedRevision khớp snapshot. Không phục hồi DELETED
   hoặc deletedAt, không RESTORE comment khi post/root không khả dụng, không mở legacy HIDDEN thiếu decision,
   không bỏ qua active hold không nhất quán. Restore plan tham chiếu đúng active HIDE. Same-state plan changed=false.
2. public-visibility predicate yêu cầu target và cả parent post/root PUBLISHED, không deleted; đây chỉ là quy tắc
   thuần đã test, **chưa được áp vào query/count/media đang phục vụ**.
3. AppealPolicy kiểm tra owner ACTIVE, decision HIDE đang active và dedup một appeal/decision; ADMIN ACTIVE review
   SUBMITTED → ACCEPTED/REJECTED, không reopen hoặc đổi terminal outcome; có stale check và reason bắt buộc.
   Accept chỉ sinh review plan; không gọi RESTORE, không thay content, không tạo notification.
4. Actor và snapshot phải do service/server auth tạo khi tích hợp. Unit test giá trị role không chứng minh server
   đã bảo vệ một HTTP API mới. revision/activeHideDecisionId và các appeal status mới chỉ thuộc thiết kế chưa persist.

Không có controller/service wiring/entity/repository mới; không API enforcement khả dụng từ thay đổi này.
Không có DB audit, appeal hoặc content inbox được ghi thật. Không tăng capability UI hoặc fake response để gọi.

## Endpoints và DTO thực tế

**T26A chưa tạo hoặc thay đổi HTTP endpoint/DTO nào.** Các endpoint đã đọc và giữ nguyên:

| Path | Method/hành vi thật |
|---|---|
| `/api/v1/admin/posts` và `/{id}` | GET list/detail PostResponseDto; DELETE id soft-delete theo T23, không HIDE/RESTORE |
| `/api/v1/admin/comments` | GET Page<AdminCommentDto> |
| `/api/v1/admin/posts/{postId}/comments/{commentId}` | DELETE soft-delete comment và published direct replies |
| `/api/v1/admin/reports/{id}` và `/{id}/review` | GET AdminReportDetailDto, PATCH review T24 có expectedState và resolutionNote |
| `/api/v1/posts`, `/{id}`, `/me` | Feed, public detail, owner list/CRUD hiện có; không reason/enforcement history mới |
| `/api/v1/posts/{postId}/comments` | GET/POST/DELETE subpath hiện có, chưa edit comment |
| `/api/v1/friends/notifications`, `/unread-count`, `/{id}/read` | Friend inbox GET, unread GET, read POST; DTO Type/actor/requestId/requestVersion/actionable/timestamps |

Ví dụ gọi endpoint thực tế đã kiểm tra read-only: `GET http://localhost:8888/api/v1/health` trả
`{"status":"UP","application":"Cirvia"}`. Không lấy payload user thật hoặc gửi lệnh hide/delete vào MySQL dev.
Ví dụ HIDE/RESTORE/appeal request/response được đánh nhãn **PROPOSED** trong ADR 0030; không phải contract đã tạo.

## Schema, contract gate và recovery

[SQL review cụ thể](../decisions/0030-t26a-enforcement-proposal.sql) gồm enforcement_cases, enforcement_decisions,
content_appeals, content_appeal_events, content_notifications. Không ALTER existing post/comment/report/user/friend
tables, không backfill/DML, không file trong Flyway/classpath. Unique command/revision/event keys và transaction
thiết kế để ghi visibility + audit + durable inbox nguyên tử; chưa triển khai hoặc chứng minh concurrency DB.

Repo active tới V12, vendor V6: số còn trống tiếp theo là **V13**, nhưng proposal T25A đã chọn candidate V13 chưa
apply. Đề xuất theo thứ tự nếu duyệt cả hai là T25A V13 → T26A V14; nếu T26A được duyệt trước phải chốt lại số.
Không giả định proposal là migration đã chạy hoặc tự tạo V14 trước khi đối chiếu DB history. Cần vendor/history/
backup preflight trong task được duyệt; chưa truy vấn MySQL metadata trực tiếp.

Không có down migration/destructive recovery: dừng new writes trước, giữ audit và visibility, forward-fix được
duyệt khi DDL dở dang; không DROP bảng hoặc mass RESTORE. Không tự thêm cleanup/retention job. Cần duyệt policy
media làm URL attachment ẩn thành 404 và xử lý shared/avatar/legacy refs, không tự thay contract đọc ảnh cũ.

## File thay đổi

8 file mới; **0 file hiện có được sửa** trong T26A:

- `backend/src/main/java/vn/cirvia/enforcement/README.md`.
- `backend/src/main/java/vn/cirvia/enforcement/policy/EnforcementPolicy.java`.
- `backend/src/main/java/vn/cirvia/enforcement/policy/AppealPolicy.java`.
- `backend/src/test/java/vn/cirvia/enforcement/policy/EnforcementPolicyTest.java`.
- `backend/src/test/java/vn/cirvia/enforcement/policy/AppealPolicyTest.java`.
- `project/docs/decisions/0030-t26a-enforcement-proposal.md`.
- `project/docs/decisions/0030-t26a-enforcement-proposal.sql` — proposal, không active migration.
- `project/docs/reports/t26a-enforcement-backend.md`.

File chính đã đọc: root/backend AGENTS, README/ARCHITECTURE/CHANGE-POLICY; Post/Comment entity/visibility/service/
repository/controller/ADMIN services/DTO, SavedPost/Like services/query; UserService/UserLockService/role/status;
Reports ADMIN service/controller/entity và tests T24; FriendNotification entity/service/repository/controller/DTO;
V3/V4/V7 và danh sách V1–V12/vendor; MediaStorage/MediaController/PostMedia/WebConfig/SecurityConfig; T25A policy/
trigger/engine/result/report/SQL proposal, appeals README, OpenAPI/contracts, POM/Maven runner/test config và
focused tests được chạy bên dưới. Không đọc hay in biến môi trường bí mật.

## Kiểm tra đã chạy

Maven bundled hiện có tại
`C:\Program Files\JetBrains\IntelliJ IDEA 2026.2.4\plugins\maven-plugin\lib\maven3\bin\mvn.cmd`;
không đổi POM/wrapper hoặc tải dependency. Lệnh từ backend, offline `-o`, TMP/TEMP/MAVEN_OPTS/Surefire tmp trên
`backend/target/t26a/tmp`; media fixtures trên `backend/target/t26a/uploads`, không chuyển sang C.

| Lệnh (qua runner trên) | Kết quả thực tế |
|---|---|
| `mvn -o -Dtest=EnforcementPolicyTest,AppealPolicyTest,ModerationPolicyTest,ModerationEngineTest test` | **47 PASS**, 0 failure/error/skip: Enforcement 20, Appeal 12, AI policy 8, AI engine 7. Compile 158 main và 50 test source files release 17 trong lượt này. |
| `mvn -o -Dtest=AutomaticModerationIntegrationTest,ModerationDisabledApiTest,AdminContentIntegrationTest,AdminReportReviewIntegrationTest,FriendNotificationIntegrationTest,PostEditDeleteSecurityTest,CommentReplyDeleteSecurityTest -DCIRVIA_MODERATION_ENABLED=false test` | **32 PASS**, 0 failure/error/skip: automatic AI 5, disabled AI 1, admin content 8, report review 10, friend notifications 6, post/comment security 1+1. |
| `mvn -o -DskipTests compile` | **PASS**, BUILD SUCCESS; sau test compile, source không đổi và compiler báo up to date. |
| GET health/OpenAPI dev 8888 | **PASS**, Cirvia UP, không enforcement/appeal/moderation API, friend notification paths hiện hữu. |
| Source hash/whitespace/docs links | Đối chiếu baseline 1.784 source files đầu T26A và 8 file mới; phạm vi bảo vệ không đổi. |

**Tổng 79 backend tests PASS = 32 mới + 47 hồi quy**, không phải 79 HTTP tests enforcement. Hai test suite integration
dùng test profile/H2, Flyway disabled; provider HTTP ở automatic AI test được stub, không live OpenAI. Tests AI
hiện có xác nhận flag/timeout không đổi publication/user/report/friend-notification state. Tests T24 và friend
notifications còn nguyên, không sửa expected để vượt kiểm tra.

System properties integration thêm:
`-DargLine=-Djava.io.tmpdir=E:/HOCTAP/26-27/DACS4/Cirvia/backend/target/t26a/tmp`,
`-Dapp.media.upload-dir=E:/HOCTAP/26-27/DACS4/Cirvia/backend/target/t26a/uploads`,
`-Dlogging.level.org.hibernate.SQL=OFF`, `-Dspring.jpa.show-sql=false`.
Pure suite cũng dùng argLine tmp tương tự. Không chạy toàn bộ backend suite hoặc MySQL migration tests.

Không có compile/test failure chưa giải quyết. Artifacts Git ignored ở `backend/target/t26a`: compile.log,
policy-tests.log, regression-tests.log, runtime-read-audit.json, source-baseline.json/source-changes.json,
git-status-before.txt/git-status-after.txt và verification-summary.json. Git worktree đã có nhiều thay đổi từ
trước; toàn bộ chúng được giữ, không stage/commit/push/reset/clean. 8 file task là untracked.

## Nghiệm thu còn bị chặn

| Yêu cầu | Tình trạng |
|---|---|
| ADMIN hide/restore, USER denied qua HTTP | **BLOCKED** schema/contract; unit chỉ kiểm tra role từ trusted snapshot. |
| Actor/time/reason/audit transaction thật | **BLOCKED**; reason/actor/transition plan đã test, chưa lưu audit. |
| Feed/profile/direct/count/saved/media/cache không leak | **BLOCKED** integration; audit có khoảng trống parent/media, predicate thuần chưa áp vào query. |
| Parent/reply/RESTORE invariants | **PURE TEST PASS**, E2E/DB query changes chưa làm. |
| Concurrent admin/request UUID, notification dedup DB | **BLOCKED**; stale/same-state logic đã test, chưa race trên DB. |
| Appeals ownership, terminal state và dedup | **PURE TEST PASS**, chưa endpoint, row, review event hoặc throttling thật. |
| Notifications cho confirmed actions đúng một lần | **BLOCKED**; mới có SQL/transaction proposal, không dùng friend inbox để giả đã phát. |
| T25A observe-only/T24/T23/friend notification hiện hữu | **REGRESSION PASS**, không thêm enforcement dependency vào AI. |

Không chạm Flutter/Web Admin hoặc build folders của chúng, không Chrome/Gradle/flutter run. Không mở/hiển thị key,
không gọi live AI, không seed hoặc mutate MySQL thật, không hide/delete dữ liệu thực, không xóa uploads.

## Handoff T26B/T26C và yêu cầu duyệt

Hiện **không có tên API T26A thật** để client dùng. Giữ nguyên API T22–T24/friend notifications. Sau task integration
được duyệt và OpenAPI đúng implementation, T26B mới dùng ADMIN enforcement/history/appeals; T26C mới dùng
owner decisions/appeals/content inbox theo recipient. Không biến ví dụ đề xuất thành endpoint giả trong client.

Cần chủ dự án duyệt [ADR/DTO/API/media compatibility](../decisions/0030-t26a-enforcement-proposal.md) và
[SQL 5 bảng](../decisions/0030-t26a-enforcement-proposal.sql), bao gồm thứ tự migration đối với T25A, trước khi tích hợp.
Theo Checkpoint A.5 của prompt T26A: **“If migration or a breaking public API change is necessary, STOP and request
owner approval”**. Phần quy tắc thuần được A.6 cho phép đã hoàn tất và kiểm thử; dừng tại phần schema/contract
cần duyệt, không triển khai T26B/T26C hoặc bật automatic enforcement.
