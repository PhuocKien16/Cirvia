# T24 — Web Admin Report Management

Ngày 18/11/2026. **Đã hoàn thành phần triển khai và kiểm thử trong phạm vi được duyệt.** Người dùng duyệt “Duyệt 2 API/policy, mutation chỉ H2” và đã Rerun backend IntelliJ. Không bắt đầu W1/T25/Chat.

## Kết quả

| Hạng mục | Trạng thái | Bằng chứng |
|---|---|---|
| Reports list / KPI / filter | PASS | MySQL thật có 1 report PENDING; all=1, pending=1, các state khác=0. KPI từ totalElements, không đếm một page. State filter ở server; type/reason chỉ trang đang tải và được ghi nhãn rõ. |
| Detail / unavailable content | PASS | GET detail mới trên MySQL thật; report #1 có targetVisibility=DELETED, targetText=null. UI hiện đúng “Nội dung không còn khả dụng”, không crash hoặc bịa history. |
| COMMENT / T23 context | PASS (H2 browser) | Full COMMENT text, mở bài liên quan qua T23 và điều hướng Comments theo postId. Không cần API content trùng lặp. |
| Review / notes / Toast | PASS (H2) | PENDING→REVIEWED→RESOLVED, DISMISSED, server actor/time/note; confirmation, double-submit guard, filtered-list/KPI refresh và Toast thật sau response xác nhận. |
| Failure / conflict | PASS / FIXED | 401/403 xóa cache riêng tư và yêu cầu đăng nhập lại; network giữ draft, không success giả, yêu cầu fresh reload; 409 refetch/detail/counts. Nếu refetch lỗi, không thông báo sai là đã tải trạng thái mới. |
| Authorization / integrity | PASS | ADMIN allowed; USER/anonymous denied; expectedState+row lock; 2 ADMIN cùng review có 1 winner/1 conflict; unique reporter-target-state giữ nguyên. Không tự xóa/ẩn nội dung hoặc khóa user. |
| Build / tests | PASS | Build production; 24 Web tests; 10 review integration + 1 compatibility + 1 browser/API/H2 test. |
| UI / regression | PASS | 1440/768px không tràn trang; T22 Dashboard/Users và T23 Posts/Comments đều mở bình thường; không runtime exception. |

**FAIL / BLOCKED:** không còn trong phạm vi được duyệt. **UNVERIFIED theo giới hạn duyệt:** không PATCH review báo cáo MySQL thật; không có ảnh report đã REVIEWED/RESOLVED hoặc COMMENT trên MySQL vì DB hiện chỉ có 1 POST PENDING. Không tạo report giả hoặc tự đổi dữ liệu thật để có ảnh. Luồng mutation, Toast và COMMENT đã kiểm thử thật qua HTTP/browser với H2 riêng; không dùng screenshot H2 làm bằng chứng MySQL.

## Hợp đồng sử dụng

| Method / route | DTO / quyền | Consumer |
|---|---|---|
| POST `/api/v1/reports` | Hợp đồng Flutter hiện có, giữ nguyên | Submit report mobile; kiểm thử compatibility hiện có |
| GET `/api/v1/admin/reports?state&page&size` | ADMIN, Spring Page<ReportResponseDto>, size 1–50 | List/KPI; server chỉ hỗ trợ state filter |
| GET `/api/v1/admin/reports/{id}` | ADMIN, AdminReportDetailDto | Report mới nhất + targetPostId/targetVisibility/targetText từ association thật |
| PATCH `/api/v1/admin/reports/{id}/review` | ADMIN, expectedState/state/resolutionNote → AdminReportDetailDto | Review theo policy đã duyệt |

State thực **PENDING / REVIEWED / RESOLVED / DISMISSED**. PENDING→REVIEWED/DISMISSED; REVIEWED→RESOLVED/DISMISSED; terminal không reopen. Reviewer lấy từ principal, thời gian từ server; note tối đa 1000 ký tự, omitted/null giữ lại, blank xóa note. Chỉ lưu lần xử lý gần nhất, không tuyên bố có audit history đầy đủ.

Server có ADMIN matcher/controller guard hiện có và AdminReportService PreAuthorize. Lock actor/report, so expectedState, kiểm tra slot state đích và flush trong transaction; stale/constraint conflict 409, invalid transition/input 400, missing ID 404. Không nhận actor/date/target để mass-assign. Report review chỉ thay fields report, không tác động post/comment/user.

V4 đã có review fields và UNIQUE reporter-target-state. Giới hạn này được giữ theo phê duyệt: nếu report khác đã chiếm state đích thì 409, report hiện tại giữ nguyên. Không merge/delete report để vượt constraint, không sửa V4 hoặc thêm/chạy migration. Xem [ADR 0026 đã duyệt](../decisions/0026-t24-report-review-proposal.md).

## File thay đổi

Backend (dưới `backend/src/main/java/vn/cirvia/reports`):

- `controller/AdminReportController.java`: thêm đúng 2 endpoint đã duyệt; GET list hiện có giữ nguyên.
- `service/AdminReportService.java`: quyền, transaction, lifecycle, conflict và mapping target context.
- `dto/AdminReportDetailDto.java`, `dto/ReviewReportRequest.java`.
- `repository/ReportRepository.java`: thêm row lock cho review; README module.
- Tests mới: `backend/src/test/java/vn/cirvia/reports/{AdminReportReviewIntegrationTest,ReportReviewBrowserBridgeTest}.java`.

Frontend (dưới `web-admin/src/features/reports`):

- `domain/report.ts`, `data/reports-api-repository.ts`.
- `application/{reports-state,use-reports,report-route,use-reported-post,report-review-state,use-report-review}.ts`.
- `presentation/views/ReportsView.vue`, `presentation/components/{ReportStateTag,ReportDetailDialog}.vue`, README.
- Ngoài module: route/menu trong `app/router/index.ts`, `app/layouts/AdminLayout.vue`; ToastService trong `main.ts`; generic type page parser trong `shared/data/content-api.ts` được dùng lại cho ReportRecord, logic runtime parser không đổi.
- Tests: `web-admin/tests/{t24-reports,t24-review}.test.ts`.
- `project/contracts/openapi.yaml`, ADR 0026 và báo cáo này.

Tái sử dụng auth/session/guard, shared HTTP client, theme Electric Blue và logo; AdminLoadError, contentDate, T23 PostContent/detail state/safe media. Không HTTP trong Vue view, không v-html, không reporter email/token/OTP/secret bổ sung. Không dựng sidebar/theme/report service trùng lặp. Các thao tác nội dung vẫn thuộc T23, tách riêng khỏi review.

## Kiểm thử thực sự đã chạy

- `npm.cmd run build`: PASS (`vue-tsc && vite build`, Vite 6.4.5). Build cuối sau kiểm tra nhánh 409/refetch lỗi PASS; không nâng/cài package.
- `npm.cmd test -- --run tests/t24-reports.test.ts tests/t24-review.test.ts`: **24/24 PASS** (11 list/data + 13 review). Bao phủ DTO projection, KPI metadata, page/filter/account isolation, no optimistic success, duplicate/oversized/unsupported action, 409 thành công/thất bại khi refetch, quyền mất hiệu lực và uncertain network retry.
- `AdminReportReviewIntegrationTest`: **10/10 PASS** trên H2 in-memory ép trong test config, Flyway disabled. Có quyền, real POST/COMMENT association, UTF-8 note, actor/time chống spoof, allowed/terminal transitions, stale/unique conflicts, unchanged targets, note preserve/clear và concurrent ADMIN.
- `ReportSecurityIntegrationTest` hiện có: **1/1 PASS**, xác nhận POST reports và quyền đọc admin vẫn tương thích. Không sửa mobile.
- `ReportReviewBrowserBridgeTest` với `-Dt24.browser=true`: **1/1 PASS**. Server H2 riêng kiểm tra JDBC H2 trước fixture, port ngẫu nhiên/run ID riêng; Vite QA 5184 qua HTTP proxy. Browser: COMMENT context, parent post, mất mạng giữ draft/không Toast giả, review và resolve có Toast/server audit, pending filter refresh, double click chỉ 2 mutation thành công cho đúng 2 transitions; stale request 409 rồi cập nhật DISMISSED mà không Toast success. DB test xác nhận post/comment/row counts giữ nguyên. Không chụp fixture làm ảnh nghiệm thu; QA server/Vite đã tự dừng.
- Browser MySQL sau Rerun: API detail/review được khai báo, detail thật, confirmation mở rồi **Hủy**, note limit 1000, tablet/guest guard/anonymous 403; không admin PATCH/DELETE. Cuối lượt report #1 vẫn PENDING, reviewer/reviewedAt null, target đã DELETED từ dữ liệu hiện có.
- Smoke cuối: Dashboard, Users, Posts, Comments đều load không data-error. Reports missing-target và empty hiện tại PASS.
- `git diff --check` file tracked trong phạm vi: exit 0; hash vùng bảo vệ không đổi, router guard khớp baseline.

Hai lỗi harness ban đầu đã xử lý: test đọc JSON bytes để tránh charset mặc định MockMvc, và script browser chờ dialog đóng trước bước resolve. Đã chạy lại đúng phần bị ảnh hưởng, không thay expected/snapshot hoặc API để vượt kiểm tra. Không chạy toàn bộ backend/mobile suite, Flutter Clean hay Gradle.

Logs trên E: `backend/target/t24/{web-build-review.log,web-review-tests.log,review-backend-tests.log,report-compatibility-tests.log,qa-browser-server.log,qa-browser.log,qa-browser-done.json}`. Bridge là opt-in, mặc định không chạy server chờ browser trong suite thông thường.

## Ảnh và bằng chứng MySQL

- [Reports list 1440px](assets/t24/reports-mysql-desktop.png).
- [Detail thật — target deleted](assets/t24/report-detail-mysql.png).
- [Pending review confirmation — đã Hủy](assets/t24/review-confirm-mysql-cancelled.png).
- [Empty REVIEWED hiện tại](assets/t24/reports-empty-final-mysql.png).
- [Kết quả detail/confirmation/guard](assets/t24/review-main-checks.json); kết quả cuối/regression tại `backend/target/t24/final-compatibility-browser.json`.

Đã xem trực tiếp ảnh detail và confirmation. Không có ảnh reviewed state MySQL do chưa có quyết định review thật; không giả trạng thái. Ảnh read-phase cũ được giữ riêng nếu cần đối chiếu lịch sử, không dùng làm bằng chứng review đã triển khai.

## Diff, bảo toàn và bàn giao

Baseline đầu T24 có **567 file**. **9 file hiện có thay đổi** đúng phạm vi (Web shell/route/Toast, reports READMEs, type signature parser, reports controller/repository, OpenAPI); file mới liệt kê ở trên. **0 thay đổi** mobile, schema/migrations, package/lockfile, SecurityConfig, auth store, global theme/logo/Vite config; logic router guard giữ nguyên. Không reset, clean, commit hoặc push các thay đổi cũ.

Diff Web source so snapshot đầu T24: **16 files changed, 515 insertions(+), 5 deletions(-)**. `git diff --stat` toàn worktree: **107 files changed, 5824 insertions(+), 5056 deletions(-)** tại lượt lấy số liệu, gồm nhiều task trước và không bao gồm tất cả file mới chưa tracked; không coi toàn bộ là diff T24. Xem `backend/target/t24/{web-diff-stat.txt,git-worktree-diff-stat.txt,source-baseline.json,source-changes.json}`.

E còn **12.84 GB trống** khi kiểm tra cuối; Chrome profile/cache đang chạy trên E, TMP/TEMP và artifact cũng trên E. Không chuyển sang C, không xóa DB/upload/evidence quan trọng. Backend chính 8888 do IntelliJ quản lý; Web Admin review ở `http://localhost:5173/reports`, API mode. Không còn API/policy T24 chờ duyệt, không cần migrate. Dừng sau T24; không triển khai W1/T25/Chat.