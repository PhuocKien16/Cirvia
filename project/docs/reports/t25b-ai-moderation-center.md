# T25B — AI Moderation Center: audit, scaffold và dependency gate

Ngày 18/11/2026. **T25B PARTIAL: frontend scaffold đã xong; queue/detail/analytics bị chặn bởi persistence và API ADMIN chưa tồn tại.**
Phạm vi theo [prompt T25B](../../prompts/webadmin/T25B-Cirvia-AI-Moderation-Center-Codex-FAST-FINAL.md).

## Phase 0 — hợp đồng T25A thực tế

| Hạng mục | Kết quả audit |
|---|---|
| Trigger tự động | PostService tạo và sửa post; CommentService tạo comment/reply → ModerationTrigger.afterCommit → worker của ModerationEngine. Không gọi AI trong transaction/request UI. |
| Sửa comment | Backend không có PATCH/PUT comment; không giả capability hoặc thêm endpoint. |
| Persistence | ModerationAnalysis là Java record, không entity JPA. Engine chỉ giữ cache `IN_MEMORY_ONLY`, tối đa 512, TTL hoàn tất 1h/cooldown lỗi 30s; không history/outbox hoặc dedup qua restart. |
| Observe-only | Provider/policy chỉ tạo tín hiệu, không hide/delete/lock/review Report/notification. Mặc định CIRVIA_MODERATION_ENABLED=false. |
| List/detail moderation | **Không có** moderation controller, DTO HTTP, ADMIN list/detail/count endpoint hoặc repository DB trong source. Không có query/paging/sort/search/filter contract AI để frontend gọi. |
| Runtime backend | Đã GET health dev 8888: UP, application=Cirvia. Đã GET `/v3/api-docs`: **không có path moderation**. Backend chạy được không đồng nghĩa có API T25B. Không restart backend. |
| Flyway | Source có V1–V12, V6 trong thư mục vendor MySQL/MariaDB; không active V13 hoặc bảng moderation. ADR 0028/SQL là proposal ngoài Flyway, chưa apply. Không truy vấn metadata/ghi MySQL trực tiếp. |
| API contract | `project/contracts/openapi.yaml` hiện không định nghĩa moderation AI. README contracts còn mô tả bootstrap cũ; audit dựa thêm controller/DTO thật và OpenAPI runtime. |
| Quyền | SecurityConfig bảo vệ `/api/v1/admin/**` bằng ADMIN. Đây không phải bằng chứng moderation endpoint tồn tại. Router kế thừa requiresAuth/requiresAdmin; không thay server guard/CORS/auth. |

Không thể list cache bằng API hiện tại; engine chỉ có find(type,id,currentText) phục vụ code nội bộ. Không lấy log,
Reports, số post hoặc số comment làm bản ghi AI. Cache record không phải response DTO đã chốt.

### Dữ liệu/status trong bộ nhớ, chưa có HTTP DTO

- `ModerationAnalysis`: observationId chỉ trong process, targetType POST/COMMENT, targetId, contentFingerprint,
  provider, decision, evaluatedAt, storageStatus IN_MEMORY_ONLY.
- `ModerationProvider.Result`: analysisStatus COMPLETED/FAILED/UNAVAILABLE; providerFlagged nullable; categoryFlags,
  categoryScores, categoryAppliedInputTypes; model, providerRequestId, errorCode, attempts. Không đổi slash key
  hoặc nullable flag. Lỗi/timeout không được biến thành unflagged/safe.
- `Decision`: recommendedAction ALLOW/WARNING/REVIEW, priority LOW/MEDIUM/HIGH, riskPriorityScore optional,
  ruleVersion, reasonCodes. WARNING reserved, chưa phát ra. Numeric ranking mặc định tắt; score không phải xác suất vi phạm.
- Manual AI review status/history: **chưa có**. ReportState PENDING/REVIEWED/RESOLVED/DISMISSED thuộc Reports.
  Publication status PUBLISHED/HIDDEN/DELETED thuộc post/comment. Không gộp ba loại trạng thái này với analysisStatus.
- Author, excerpt, post/comment links, timestamp nội dung có ở module Posts/Comments riêng, chưa có aggregation DTO
  gắn analysis. Không ghép dữ liệu tùy tiện phía browser để giả queue. Bản ghi lỗi cũng chỉ transient.

### API liên quan đang có, không phải AI moderation

| Endpoint | Hợp đồng thật đã đọc |
|---|---|
| GET `/api/v1/admin/posts` | page/size/q/visibility, Page<PostResponseDto>; có id/text/author ID/name/avatar/email, media, visibility, createdAt, counts/flags tương tác. Không có AI. |
| GET `/api/v1/admin/posts/{id}` | PostResponseDto, không analysis/history. |
| GET `/api/v1/admin/comments` | page/size/q/visibility/postId, Page<AdminCommentDto>; id, postId, authorId/name/avatarId, text, parentCommentId, visibility, createdAt. Không có detail AI hoặc model/score. |
| GET `/api/v1/admin/reports` | state/page/size, tối đa 50, sort createdAt DESC; ReportResponseDto/metadata. |
| GET `/api/v1/admin/reports/{id}` | AdminReportDetailDto gồm report, targetPostId/visibility/text theo quyền. Không model/AI analysis. |
| PATCH `/api/v1/admin/reports/{id}/review` | Nghiệp vụ T24 có expectedState/state/resolutionNote; không gọi hoặc sửa trong T25B. |

ReportsApiRepository.statistics() hiện dùng metadata qua các request list báo cáo, không phải aggregate AI.
Không có endpoint tổng AI, trend/category distribution hoặc manual review AI được xác minh.

## Đã triển khai

1. Route lazy `/moderation`, tên moderation, dưới AdminLayout đã có; không đổi guard hoặc route cũ.
2. Sidebar desktop/mobile thêm “Kiểm duyệt AI”, icon shield trong nhóm Kiểm duyệt; breadcrumb dùng cùng nhãn.
3. ModerationView dùng PageHeader, PrimeVue Message/Tag và W1 design tokens. Tiêu đề “Trung tâm kiểm duyệt AI”,
   mô tả AI hỗ trợ/Admin quyết định, nhãn “Chỉ quan sát”. Hiển thị rõ “Lịch sử phân tích AI chưa sẵn sàng”,
   không nói rằng toàn hệ thống có 0 kết quả.
4. Các link tới Reports/Posts/Comments hiện hữu; điều hướng bàn phím, heading/landmark/aria-label và focus style
   kế thừa W1. Nội dung flex/wrap, link cao tối thiểu 44px, padding nhỏ hơn và link xếp dọc dưới 768px; không bảng tràn.
5. Tài liệu feature chỉ rõ dependency gate và nơi bổ sung typed repository/composable khi có hợp đồng được duyệt.

Trang không gọi mạng nên không có request giả, mock queue, bộ lọc hoặc nút Retry giả. Không cần invent domain type,
DTO hoặc repository trả mảng rỗng. Không có counter 0, risk badge cho nội dung giả, placeholder chart hay loading
skeleton kéo dài khi chức năng chưa có nguồn dữ liệu. Không tự phát hiện capability bằng cách gọi endpoint phỏng đoán.

## File thay đổi so với đầu T25B

4 file hiện có:

- `web-admin/src/app/router/index.ts` — chỉ thêm route con được prompt T25B cho phép.
- `web-admin/src/shared/components/AdminSidebar.vue` — thêm link menu.
- `web-admin/src/shared/components/NavBar.vue` — thêm nhãn breadcrumb.
- `web-admin/src/features/moderation/README.md` — trạng thái thật, giới hạn và hướng tích hợp.

4 file mới:

- `web-admin/src/features/moderation/presentation/views/ModerationView.vue`.
- `web-admin/tests/t25b-access.test.ts`.
- `project/docs/decisions/0029-t25b-moderation-read-contract-proposal.md`.
- `project/docs/reports/t25b-ai-moderation-center.md`.

Đã đọc root README/AGENTS/ARCHITECTURE/CHANGE-POLICY và web-admin/AGENTS; router, shell/menu/breadcrumb, styles,
PageHeader, ReportsView/repository/domain, core HTTP/env/auth store, package/scripts/config và các test liên quan;
T25A provider/result/analysis/policy/engine/trigger, Post/Comment hooks và controller/DTO ADMIN,
SecurityConfig, active migration V3/V4/danh sách V1–V12/vendor, contracts/OpenAPI, ADR 0028/SQL/report.

## Kiểm tra thực sự đã chạy

| Lệnh / kiểm tra | Kết quả |
|---|---|
| `npm.cmd run build` từ web-admin | **PASS**: vue-tsc và Vite production build. Route moderation được lazy chunk riêng khoảng 1.98 kB. |
| `npm.cmd run test -- --run` từ web-admin | **79 PASS, 8 files**: 6 test route/guard mới + 73 test auth/T22/T23/T24/W1 hiện có. |
| Test route dùng production router | ADMIN vào moderation; 5 route cũ còn điều hướng được; anonymous bị redirect; USER logout/redirect; session expired bị từ chối sau verify; ADMIN refresh được vào sau verify. |
| Health/OpenAPI localhost 8888 | **PASS**, Cirvia UP và không moderation path. Chỉ GET read-only, không login/seed/mutation. |
| Diff/whitespace/source preservation | Kiểm tra SHA-256 so baseline 1.779 file và diff task, không sửa backend/mobile/contracts/guard/package/lock/auth/session. |
| Browser ADMIN thật / E2E dữ liệu AI | **NOT VERIFIED**. Test guard dùng memory history và session stub; không gọi backend login và không chứng minh server authorization cho API chưa tồn tại. |
| List/detail/paging/filter/risk/error AI với API thật | **BLOCKED**: không persisted data/list API. Chưa thể nghiệm thu các state này. |
| Responsive 1440/1280/768/390, keyboard bằng browser | **NOT RUN** trong T25B; CSS được rà soát và typecheck/build qua. Không chụp screenshot hoặc mở Chrome. |
| Lint | **NOT AVAILABLE**: package.json không có script lint; không thêm tool/dependency. |

Lần build/test đầu bị sandbox từ chối spawn esbuild (`EPERM`), đã chạy lại bằng cơ chế cấp quyền của môi trường;
hai lệnh cuối exit 0, không sửa script/config để né kiểm tra. Build còn warning chunk index khoảng **502.06 kB**
vượt 500 kB (W1 đã có warning cùng loại); không đổi cấu hình giới hạn hoặc refactor ngoài nhiệm vụ.
Không có lỗi test/typecheck/build chưa xử lý trong scaffold.

Logs/artifacts local, Git ignored: `backend/target/t25b/{web-build.log,web-tests.log,web-build-sandbox.log,
web-tests-sandbox.log,live-read-audit.json,source-baseline.json,source-changes.json,git-status-before.txt,git-status-after.txt}`.
Full worktree đã có rất nhiều thay đổi từ trước; không coi toàn git diff là T25B, không stage/commit/push/reset/clean.

## Tự kiểm tra bằng browser sau khi chạy frontend

1. Giữ backend dev port 8888 và cấu hình frontend đang có. Chạy `npm.cmd run dev` trong web-admin nếu chưa chạy;
   đăng nhập bằng tài khoản ADMIN hợp lệ của dự án, mở menu Kiểm duyệt AI hoặc `/moderation`.
2. Kiểm tra heading/breadcrumb/active menu, trạng thái chưa sẵn sàng và link tới Reports/Posts/Comments. DevTools
   không có request moderation hoặc OpenAI từ trang này. Các API của trang đích vẫn hoạt động theo luồng cũ.
3. Kiểm tra 1440, 1280, 768, 390px: không tràn ngang trang, menu drawer trên mobile, các link xếp dọc ở 390px;
   Tab/Enter tới link, skip-link và menu. Không tạo fake data để chụp ảnh.
4. Trong phiên chưa đăng nhập, mở trực tiếp `/moderation` phải về login. USER/session hết hạn phải theo xử lý
   hiện có. Khi được mở API đọc mới, kiểm thử ADMIN/USER/anonymous trực tiếp tại server trước nghiệm thu queue.

## Chưa triển khai và phê duyệt cần có

Queue DataTable, list/detail drawer, filters/server pagination, summary/trend charts, safe error diagnostics và
manual-review history chưa có nguồn API. Không giả định endpoint hoặc ghi fixture vào MySQL để làm giao diện.
Không T26 enforcement, không sửa Backend/DB/Flyway, Flutter, T22–T24 data/action/auth hoặc dependencies.

[ADR 0029](../decisions/0029-t25b-moderation-read-contract-proposal.md) chứa đề xuất cụ thể, **chưa triển khai**:
hoàn tất persistence/outbox V13 T25A rồi thêm hai GET ADMIN list/detail với DTO/filter/paging/order/security/error
semantics. Aggregates chỉ là tùy chọn ngoài hợp đồng tối thiểu; manual review không được suy diễn từ Reports.

**Dừng ở dependency gate sau khi hoàn tất phần frontend được phép.** Prompt T25B Phase 0 quy định:
“If there is no persisted moderation data or no API allowing ADMIN to list it”, chỉ scaffold và dừng để chủ dự án
duyệt một task Backend contract riêng. Cần phê duyệt phạm vi persistence/API ở ADR 0028 + 0029 trước khi làm tiếp
queue có dữ liệu thật. Không suy ra việc giao T25B là phê duyệt migration V13 hoặc API Backend mới.
