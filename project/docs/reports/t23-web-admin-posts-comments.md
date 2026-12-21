# T23 — Web Admin Posts & Comments

Ngày 17/11/2026. Đã hoàn thành phạm vi T23 sau khi người dùng duyệt **“Duyệt API/policy, mutation chỉ H2”** và Rerun backend IntelliJ. Dừng tại T23, không bắt đầu T24.

## Kết quả nghiệm thu

| Hạng mục | Trạng thái | Bằng chứng |
|---|---|---|
| Posts | PASS | API MySQL thật: 8 bài; total/order/trang 2 khớp server; search tác giả, empty, visibility filter; detail ảnh đơn và đủ 5 ảnh D6A tải được. |
| Comments | PASS | API MySQL thật: 21 bình luận; paging, postId filter đúng; detail có parentCommentId và mở context bài thực. |
| Authorization | PASS | ADMIN được phép; USER/anonymous bị từ chối cả 5 thao tác trong H2 integration. MySQL anonymous GET bị 403; route không phiên về Login. API mobile vẫn giữ ownership cũ. |
| Build & Tests | PASS | Build production + TypeScript; 18 Vitest; 10 backend integration/ownership tests và 1 browser/API/H2 test thành công. |
| Visual QA | FIXED / PASS | Đã sửa avatar bị CSS giãn rộng ở hai header detail; kiểm tra lại 32×32. Desktop 1366px, 1024/768px không tràn trang; bảng có cuộn nội bộ. |

**FAIL / BLOCKED:** không còn trong phạm vi được duyệt. **UNVERIFIED:** cố ý không submit DELETE trên MySQL dev theo giới hạn phê duyệt; không coi ảnh confirmation là bằng chứng mutation MySQL. Mutation được kiểm tra thật từ browser → API → H2 và đối chiếu database H2, không mock response. Không có claim chạy toàn bộ backend/mobile suite.

## Hợp đồng thực tế và quyền

Các endpoint mới theo [ADR 0025 đã duyệt](../decisions/0025-t23-admin-content-proposal.md); đã hiện trong OpenAPI server 8888 sau Rerun:

| Capability | Endpoint | Backend guard | UI |
|---|---|---|---|
| Posts list/search/page | GET `/api/v1/admin/posts` | ADMIN matcher hiện có + service PreAuthorize | Bảng server paging |
| Post detail | GET `/api/v1/admin/posts/{id}` | ADMIN | Nội dung, trạng thái, ảnh thật kể cả hidden/deleted |
| Delete post | DELETE `/api/v1/admin/posts/{id}` | ADMIN | Confirmation, pending, chặn trùng, chỉ success sau 204 |
| Comments list/search/page | GET `/api/v1/admin/comments` | ADMIN | Bảng global, postId filter |
| Comment detail/context | AdminCommentDto từ list + GET admin post thực | ADMIN | Full text, parent ID, mở bài liên quan |
| Delete comment | DELETE `/api/v1/admin/posts/{postId}/comments/{commentId}` | ADMIN | Xác nhận phạm vi target + published direct replies |

`page` bắt đầu 0; `size` 1–100, UI mặc định 10 và lựa chọn 5/10/20/50. `q` tìm text hoặc displayName tác giả tại DB, tối đa 120 ký tự; `%`, `_`, `!` được escape để tìm literal. `visibility` là PUBLISHED/HIDDEN/DELETED thực. Comments có `postId` tùy chọn. Response Spring Page dùng totalElements/number/size/totalPages từ server, sắp createdAt DESC rồi id DESC; không tính tổng từ một page.

Chỉ route ADMIN mới đọc toàn bộ trạng thái/bỏ block cá nhân. Không sửa API feed/comment mobile hoặc policy tác giả. Delete là soft-delete idempotent, không xóa vật lý post/comment/media/likes/uploads; xóa bình luận kiểm tra đúng post trước mutation và chỉ đánh dấu direct replies đang published như phạm vi đã duyệt. Không hide/restore/bulk/report/AI.

## File thay đổi

Backend mới (dưới `backend/src/main/java/vn/cirvia`):

- `posts/controller/AdminPostController.java`, `posts/service/AdminPostService.java`, `posts/service/AdminContentQuery.java`.
- `comments/controller/AdminCommentController.java`, `comments/service/AdminCommentService.java`, `comments/dto/AdminCommentDto.java`.
- Thêm query admin vào `posts/repository/PostRepository.java`, `comments/repository/CommentRepository.java`.
- Test: `backend/src/test/java/vn/cirvia/posts/{AdminContentIntegrationTest,AdminContentBrowserBridgeTest}.java`.

Web (dưới `web-admin/src`):

- Posts: `features/posts/domain/post.ts`, `data/posts-api-repository.ts`, `application/{use-posts,use-post-detail,post-detail-state}.ts`, `presentation/views/PostsView.vue`, `presentation/components/{PostContent,PostDetailDialog}.vue`, README.
- Comments: `features/comments/domain/comment.ts`, `data/comments-api-repository.ts`, `application/use-comments.ts`, `presentation/views/CommentsView.vue`, README.
- Dùng chung: `shared/components/{ContentTable,ContentDeleteDialog,ContentMedia,ContentStatus}.vue`, `shared/application/{content-list-state,content-route,admin-content-session}.ts`, `shared/data/content-api.ts`, `shared/domain/content-page.ts`, `shared/utils/content-format.ts`.
- Thêm 2 routes lazy vào `app/router/index.ts`, 2 menu links và nav wrap ở `app/layouts/AdminLayout.vue`; giữ shell/theme/T22 screens.
- Tests: `web-admin/tests/{t23-content,t23-integration}.test.ts`.
- `project/contracts/openapi.yaml`, ADR 0025 và báo cáo này.

Tái sử dụng shared HTTP client, auth/session/store/guard, UserAvatar, AdminLoadError, theme Electric Blue và logo Cirvia. Backend dùng lại PostResponseDto, media batch service, like summaries và comment counts. Không HTTP trong Vue component; không v-html hoặc arbitrary HTML. URL ảnh chỉ HTTP(S), từ chối credential-bearing/inline/local URLs, có fallback khi ảnh lỗi. Không tạo link user-ID giả vì T22 chưa có route detail người dùng theo ID.

## Kiểm thử đã chạy

- `npm.cmd run build`: PASS, `vue-tsc && vite build`; build cuối sau sửa avatar thành công (Vite 6.4.5). Không thêm/nâng package.
- `npm.cmd test -- --run tests/t23-content.test.ts tests/t23-integration.test.ts`: **18/18 PASS**. Bao phủ media URL/legacy/D6A, server metadata, query/session isolation, duplicate delete, failure/no optimistic success, quyền mất hiệu lực, detail lifecycle và trang cuối sau xóa.
- Maven offline, H2 in-memory, Flyway disabled, selectors `AdminContentIntegrationTest,PostEditDeleteSecurityTest,CommentReplyDeleteSecurityTest`: **10/10 PASS**, 0 failure/error/skip. Không tác động MySQL.
- `AdminContentBrowserBridgeTest` với `-Dt23.browser=true`: **1/1 PASS**. Test xác minh JDBC H2 trước khi tạo fixture trong DB test, mở server port ngẫu nhiên, browser qua Vite QA riêng (5183) và HTTP proxy tới H2. Xác nhận post/comment/reply DELETED nhưng số rows vật lý giữ nguyên. Test data chỉ nằm ở test H2, không seed vào MySQL/app runtime.
- Browser H2: page 2, escaped HTML không thực thi, ảnh lỗi fallback, xóa bài, xóa root/reply, offline/retry, responsive; double click chỉ có **1 DELETE bài + 1 DELETE bình luận**. Không uncaught runtime error. Server/Vite QA đã tự dừng sau test.
- Bridge có opt-in cấp class; kiểm tra chạy không bật cờ: 1 skip dự kiến, BUILD SUCCESS, không khởi động Spring/DB. Đây là kiểm tra cơ chế opt-in, không tính vào 11 backend tests PASS ở trên.
- Browser MySQL: totals 8/21 đối chiếu API, first/second page IDs đúng thứ tự, search tác giả, empty, visibility, filter postId, parent context, ảnh thật 1 và 5, mở/hủy confirmation, guest guard và anonymous denial; request monitor chỉ GET/OPTIONS trong lượt quản trị này, **không DELETE/PATCH nội dung thật**.
- Smoke T22 sau thêm nav: phiên test cũ hết hạn được đưa về Login; đăng nhập lại ADMIN thành công, Dashboard và Users mở bình thường. Không sửa auth store/guard để vượt kiểm tra.
- `git diff --check` các file tracked trong phạm vi T23: exit 0. Đối chiếu lại hash khi chốt: 7 file baseline thay đổi đúng phạm vi, 0 file vùng bảo vệ thay đổi; logic router guard khớp nguyên bản baseline.

Logs cục bộ E: `backend/target/t23/{web-build.log,web-tests.log,backend-tests.log,browser-h2-server.log,browser-h2.log,browser-opt-in-check.log}`. Kết quả browser: [MySQL](assets/t23/mysql-browser-checks.json), [UI sau sửa](assets/t23/final-ui-checks.json); H2 ở `backend/target/t23/browser-done.json`.

## Ảnh thực tế

- [Posts — MySQL thật, 1366px](assets/t23/posts-mysql-desktop.png).
- [Comments — MySQL thật, 1366px](assets/t23/comments-mysql-desktop.png).
- [Post detail — 5 ảnh thật, avatar đã sửa](assets/t23/post-detail-mysql.png).
- [Confirmation trên dữ liệu thật — đã Hủy](assets/t23/delete-confirm-mysql-cancelled.png).
- [Empty search trên API thật](assets/t23/posts-empty-mysql.png).
- [Posts H2 QA](assets/t23/h2-posts-desktop.png), [Comments H2 QA](assets/t23/h2-comments-desktop.png): ảnh riêng của dữ liệu test in-memory, không dùng làm bằng chứng dữ liệu MySQL.

Đã xem trực tiếp ảnh Posts, Comments và detail, không chỉ ghi file screenshot. Ảnh detail trước sửa bị thay bằng ảnh đã xác minh sau sửa; không tạo thêm hàng loạt artifact.

## Diff, bảo toàn và bàn giao

Baseline T23 có 535 file, giữ nguyên từ worktree đang làm. Có 7 file baseline thay đổi đúng phạm vi: router/layout, hai README feature, hai repository query và OpenAPI; các file T23 mới liệt kê ở trên. **0 thay đổi** ở mobile, schema/migration, package/lockfile, SecurityConfig, auth store, global theme, logo hoặc Vite config. Guard router giữ nguyên logic hiện có. Không reset/clean/commit/push và không ghi đè thay đổi T22.

`git diff --no-index --stat` Web source so với snapshot đầu T23: **26 files changed, 592 insertions(+), 8 deletions(-)**. File mới backend/tests chưa commit nên không nằm trong thống kê tracked từ HEAD. `git diff --stat` toàn worktree ghi **103 files changed, 5729 insertions(+), 5054 deletions(-)** tại lượt lấy số liệu, gồm nhiều task cũ, tuyệt đối không coi toàn bộ là T23. Chi tiết tại `backend/target/t23/{web-source-diff-stat.txt,git-diff-stat-worktree.txt,source-baseline.json,source-changes.json}`.

Tiếp tục trên `E:\HOCTAP\26-27\DACS4\Cirvia`; kiểm tra cuối còn **12.89 GB trống**. Profile/cache Chrome đang chạy trên E, TMP/TEMP và test artifacts cũng trên E. Không chuyển dữ liệu sang C, không xóa database/upload/evidence quan trọng. Backend chính 8888 do IntelliJ người dùng quản lý; Vite review tại `http://localhost:5173` (API mode). Không cần migrate hoặc chạy Flutter Clean/Gradle. Không còn API/policy chờ duyệt cho T23; không tự chuyển T24.
