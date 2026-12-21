# T26B — Web Admin moderation actions và appeals

Ngày 18/11/2026. **T26B PARTIAL/BLOCKED: đã hoàn tất phần trình bày độc lập có hợp đồng thật; workflow enforcement,
appeals và audit chưa thể tích hợp do thiếu API T26A.** Theo [prompt T26B](../../prompts/webadmin/T26B-Cirvia-WebAdmin-Moderation-Appeals-Codex-FAST-FINAL.md).

## Audit hợp đồng đã xác minh

Đã đọc source controller/DTO/service/security và GET OpenAPI của backend đang chạy localhost:8888. Health trả
`{"status":"UP","application":"Cirvia"}`; OpenAPI không có path enforcement, appeal, moderation, hide hoặc restore.
Không kết luận API đã tồn tại từ tên task, README hay proposal SQL.

T26A hiện chỉ có EnforcementPolicy/AppealPolicy thuần, không controller, Spring service wiring, entity/repository
hoặc audit/inbox row. Appeals chỉ có README. Active Flyway source tới V12, V6 theo vendor; không active V13/V14.
SQL T25A/T26A ở docs/decisions là proposal chưa apply; chưa truy vấn metadata hoặc ghi MySQL.

### Endpoint map thực tế

Tất cả path dưới có prefix `/api/v1`; `/admin/**` yêu cầu ADMIN tại SecurityConfig. ADMIN services Posts/Comments
và Reports cũng dùng kiểm tra quyền phía server. Không đổi quyền hoặc CORS.

| Method/path | Request/DTO thật | Semantics |
|---|---|---|
| GET `/admin/posts` | page=0, size=10 (1–100), q <=120, visibility optional; Page<PostResponseDto> | Sort createdAt DESC,id DESC; các visibility thật PUBLISHED/HIDDEN/DELETED |
| GET `/admin/posts/{id}` | PostResponseDto | ID dương; author ID/name/avatar, text/media, visibility/createdAt và counts/flags tương tác; không decision/reason/audit |
| DELETE `/admin/posts/{id}` | Không body, 204 | T23 soft-delete DELETED/deletedAt; không phải HIDE và không có RESTORE |
| GET `/admin/comments` | page/size/q/visibility như Posts, thêm postId; Page<AdminCommentDto> | id/postId/authorId/name/avatarId/text/parentCommentId/visibility/createdAt |
| DELETE `/admin/posts/{postId}/comments/{commentId}` | Không body, 204 | Kiểm tra comment thuộc post; soft-delete comment và published direct replies |
| GET `/admin/reports` | state optional, page=0,size=10, server cap 50; Page<ReportResponseDto> | Sort createdAt DESC; không phải enforcement queue hoặc AI results |
| GET `/admin/reports/{id}` | AdminReportDetailDto | report, targetPostId nullable, targetVisibility nullable, targetText nullable |
| PATCH `/admin/reports/{id}/review` | expectedState, state, resolutionNote optional <=1000; trả AdminReportDetailDto | PENDING → REVIEWED/DISMISSED; REVIEWED → RESOLVED/DISMISSED; terminal không reopen; stale/uniqueness race 409 |

ReportResponseDto có target type/id/snippet/author và reporter; state/reviewedById/reviewedAt/resolutionNote là
trạng thái xử lý báo cáo. Target text bị loại khi DELETED theo service hiện hữu; frontend giữ trạng thái không
còn khả dụng, không tìm text qua endpoint public để thay thế.

Không có endpoint HIDE/RESTORE post/comment, GET appeals list/detail, quyết định appeal, enforcement audit list,
notification-backed decision status hoặc persistent AI detail. Phần adapter/actions T26B chưa thể có DTO thật.

### Bốn loại trạng thái độc lập

- Content visibility: PUBLISHED/HIDDEN/DELETED. Badge mới lấy đúng `AdminReportDetailDto.targetVisibility`, không
  suy ra từ trạng thái báo cáo. Đây là trạng thái riêng của target, không phải trạng thái hiệu lực của parent tree.
- Report state: PENDING/REVIEWED/RESOLVED/DISMISSED. Không có REJECTED của Reports, không đổi thành content state.
- Appeal state: chưa có persisted enum/API. SUBMITTED/ACCEPTED/REJECTED mới là candidate trong policy/SQL T26A,
  không tạo type API frontend hoặc controls dựa trên nó.
- AI: COMPLETED/FAILED/UNAVAILABLE, advisory ALLOW/WARNING/REVIEW và priority LOW/MEDIUM/HIGH hiện chỉ trong cache
  T25A. Chưa có HTTP DTO/manual review state; WARNING reserved, không coi risk/flag là quyết định Admin.

## Feature table và phần đã làm

| Feature | Trạng thái T26B | Hành vi/phụ thuộc |
|---|---|---|
| POSTS | **PARTIAL** | T23 list/detail/filter/status/delete giữ nguyên. HIDE/RESTORE, reason dialog và refresh sau enforcement **BLOCKED** vì không API write/case revision/result. |
| COMMENTS | **PARTIAL** | T23 list/post filter/reply context/status/delete giữ nguyên. HIDE/RESTORE và xử lý parent status qua enforcement **BLOCKED**. |
| AI CENTER | **BLOCKED** | T25B scaffold giữ nguyên; không persisted analysis list/detail/context để gắn action. Không tạo mock review record hoặc inference từ browser. |
| REPORTS | **PARTIAL** | Thêm badge trạng thái nội dung riêng từ DTO thật, giải thích khác report state. Context links và review T24 tiếp tục dùng APIs đang có; enforcement action **BLOCKED**. |
| APPEALS | **BLOCKED** | Không API list/detail/review; không thêm route/page, service trả mảng rỗng hoặc approve/reject giả. |
| AUDIT | **BLOCKED** | Không API history. Giữ “Thông tin xử lý gần nhất” và thông báo không có lịch sử đầy đủ; không biến latest review thành timeline giả. |

Chi tiết phần mới trong ReportDetailDialog:

1. Tái sử dụng ContentStatus/PrimeVue Tag và W1 tokens để hiện PUBLISHED → “Đang hiển thị”, HIDDEN → “Đã ẩn”,
   DELETED → “Đã xóa”. Không badge khi targetVisibility null; không fallback thành PUBLISHED.
2. Label “Trạng thái nội dung” tách khỏi ReportStateTag ở heading báo cáo. Có mô tả rằng xử lý báo cáo và
   visibility là độc lập. Với COMMENT, ghi rõ trạng thái riêng của bình luận không xác nhận trạng thái post/root.
   Không suy diễn effective visibility khi DTO không trả parent states.
3. Heading/status flex wrap, label bằng chữ và badge có nhãn; giữ các breakpoint/dialog/focus của W1.
4. Không đổi điều kiện targetAvailable, auth check, mutation/confirmation/close guards, report review transaction,
   post loading hoặc routing. Link “Xem bài viết” dùng ADMIN detail trong dialog; “Quản lý bình luận của bài” dùng
   route comments?postId đã có. Không link hidden content qua endpoint public và không tự mở thêm quyền.

Không dùng DELETE thay cho HIDE. Không thêm nút HIDE/RESTORE disabled giả, optimistic success, fake queue, chart,
decision hoặc audit. Không đổi định nghĩa dữ liệu, inference/scoring, policy hoặc trạng thái server để làm UI.

## Các hợp đồng tối thiểu còn thiếu

Đây là **yêu cầu Backend, chưa phải endpoint đang tồn tại**, chi tiết review ở
[ADR T26A](../decisions/0030-t26a-enforcement-proposal.md) và [SQL proposal](../decisions/0030-t26a-enforcement-proposal.sql).
Không tự thực hiện Backend hoặc migration trong T26B.

| Capability cần có | Dữ liệu/quy tắc cần chốt trước tích hợp |
|---|---|
| Post/comment enforcement | Case/effective visibility/current revision/active hold; write HIDE/RESTORE có reason, idempotency key, expected revision; actor từ server và kết quả đã commit |
| Result/conflict | Stable decision ID, before/after, actor/time, public reason; 400/401/403/404/409/422/5xx có safe errors theo implementation; 409 phải reload snapshot thật |
| Appeals | ADMIN list/detail/review, metadata paging/filter, target/owner/decision/reason/status/version/time; quyết định tuân đúng enum/restore semantics của server |
| Audit | ADMIN history có actor/action/target/reason/before-after/time, sorted/paged/count đúng; private fields phân quyền, không copy ra public/owner preview |
| Decision notifications | Durable event/inbox sau commit, status để client đọc lại; không khẳng định đã gửi/đã đọc nếu server chưa xác nhận |
| AI context | Persistent analysis/target DTO và ADMIN read API theo ADR 0029, không dùng transient observationId làm durable reference |

Các path như `/admin/posts/{id}/enforcement`, nested comment enforcement, `/admin/appeals` và history/inbox mới
trong ADR 0030 đều **PROPOSED**, không được thêm vào repository production của frontend. Sau khi Backend được
triển khai và contract chốt mới tạo adapter/composable dùng centralized HTTP client và controls tương ứng.

## Kiểm tra và bằng chứng

| Kiểm tra/lệnh từ web-admin | Kết quả |
|---|---|
| `npm.cmd run build` | **PASS**, script chạy vue-tsc và Vite production build. |
| `npm.cmd run test -- --run` | **79 PASS / 8 files**: auth 4, T22 14, T23 content 4 + integration 14, T24 reports 11 + review 13, W1 13, T25B access/navigation 6. |
| GET health/OpenAPI localhost 8888 | **TESTED**: UP, xác minh method map ở trên, không T26A/AI moderation path. |
| Anonymous GET `/admin/posts`, `/admin/comments`, `/admin/reports` | **TESTED**: cả ba trả **403**, không gửi token/credentials hoặc tạo user. |
| Type/data/state/auth regression | **TESTED bằng test suite hiện có**; T24 conflict/forbidden/late response và route session guards còn pass, không chứng minh API enforcement chưa tồn tại đã hoạt động. |
| ADMIN login/browser E2E, USER token thật | **NOT TESTED**: không sử dụng phiên/credentials ADMIN/USER thật trong lượt T26B; anonymous 403 không thay thế USER/ADMIN E2E. |
| HIDE/RESTORE/reason/duplicate click/409 enforcement | **BLOCKED** API, không mô phỏng thành công. |
| Appeal approve/reject, audit list | **BLOCKED** API. |
| Responsive 1440/1280/tablet và keyboard bằng browser | **NOT TESTED** trong lượt này; CSS flex/wrap/breakpoint được rà soát, không mở Chrome hoặc tạo profile/screenshot. |
| Lint | **NOT AVAILABLE**, package.json không có script lint; không thêm dependency hoặc cấu hình. |

Không thêm test mới cho phần trình bày nhỏ; dùng compile/typecheck và suite hồi quy hiện hữu. Các fixture/mock chỉ
trong automated tests đã có, không thêm mock runtime/dữ liệu giả cho UI. Build còn warning chunk index khoảng
502.06 kB vượt 500 kB như trước; không đổi threshold hoặc refactor bundle ngoài nhiệm vụ. Không còn lỗi
typecheck/test/build đã biết. Không chạy backend suite trong task frontend này.

Build/test dùng cơ chế cấp quyền môi trường đã dùng cho esbuild ở T25B; TMP/TEMP và artifacts ở E, không chuyển
sang C. Artifacts Git ignored trong `backend/target/t26b`: web-build.log, web-tests.log, runtime-contract-audit.json,
anonymous-admin-read.json, source-baseline.json/source-changes.json, git-status-before.txt/git-status-after.txt,
verification-summary.json và bản component trước thay đổi. Không dùng artifacts làm dữ liệu production.

## File và preservation

- Sửa `web-admin/src/features/reports/presentation/components/ReportDetailDialog.vue` — chỉ template, import
  ContentStatus và scoped style; không thay luồng mutation/application/data.
- Thêm `project/docs/reports/t26b-webadmin-moderation-appeals.md`.

Đã đọc root/web-admin AGENTS, README/ARCHITECTURE/CHANGE-POLICY; route/auth guards/store/HTTP client, shell/menu,
Reports view/detail/domain/repository, report review/reported post composables, Posts/Comments views/detail/table/
delete/status helpers và route query hiện có, Moderation scaffold, scripts/package; Backend ADMIN controllers/
DTO/services/validation/security, enforcement/appeals module, active migration list, T26A proposal/report và
OpenAPI source/runtime. Không đổi contract chỉ vì proposal có tên trường giống ví dụ task.

Baseline đầu task có 1.793 source files; so sánh SHA-256 và diff trước/sau để bảo toàn uncommitted work. Git status
task: component đã là untracked từ trước và tiếp tục untracked; report mới untracked. Không coi mọi git diff của
worktree là T26B; không stage/commit/push/reset/clean.

Không đổi Backend/DB/MySQL/Flyway, Flutter/mobile/build, package/lockfile/CI/guard, router/auth/session/core,
repositories/domain/model hoặc AI provider/scoring. Không xóa upload, không seed dữ liệu, không gọi OpenAI từ
browser và không lộ token/key trong UI/logs. T22–T25B/W1 hiện có được giữ, phần phụ thuộc T26A dừng tại gate.

## Manual Admin E2E sau khi có phiên hợp lệ

1. Với backend 8888/frontend hiện có, đăng nhập bằng ADMIN hợp lệ. Vào Reports, mở một report có target thật;
   kiểm tra report state ở heading và content badge ở khối nội dung đúng response GET detail.
2. Với comment report, kiểm tra câu nhắc own state, post detail link và comments?postId filter trong ADMIN context.
   Target bị xóa/null không hiện text fallback hoặc badge PUBLISHED giả. Không đổi dữ liệu MySQL để tạo fixture.
3. Kiểm tra viewport 1440/1280/768/390: heading/status wrap, dialog trong viewport, Tab/Enter/focus/Đóng hoạt động;
   giữ confirmation/escape guard trong lúc review đang chạy.
4. T23/T24 actions theo quyền và quy trình test đã được phép, không dùng dữ liệu người dùng thật cho thao tác
   destructive. Sau khi API T26A thật xuất hiện mới nghiệm thu HIDE/RESTORE/Appeals/Audit trong task tích hợp riêng.

**Dừng ở T26B.** Không tạo Appeals route khi thiếu list API, không sửa Backend để vượt dependency gate và không
bắt đầu T26C/T27. Mục 1 của prompt yêu cầu dừng feature phụ thuộc khi thiếu API/DTO; trạng thái này đã được báo rõ.
