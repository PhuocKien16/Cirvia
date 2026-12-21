# T22 — Web Admin Dashboard & User Management

Ngày: 17/11/2026. Phạm vi: Dashboard, Users, chi tiết, khóa/mở khóa theo policy đã duyệt. Dừng tại T22.

## Kết quả

Đã triển khai và kiểm thử phần T22 được cho phép. Web chạy bằng **API thật**, không dùng dữ liệu mock để nghiệm thu. Người dùng duyệt API/policy và test mutation H2; **chưa cho thao tác MySQL thật**. Không gửi PATCH khóa/mở khóa lên backend dev trong kiểm tra trình duyệt.

| Hạng mục | Trạng thái | Bằng chứng / giới hạn |
|---|---|---|
| Dashboard | PASS | Đối chiếu toàn bộ API thật: 7 tài khoản, 7 ACTIVE, 0 SUSPENDED, 1 ADMIN; không đếm từ một trang, không có trend/bài viết/report giả. |
| Users list / search / filter | PASS | 7 rows API thật, tìm đúng email trả 1 kết quả; lọc SUSPENDED trả 0 đúng dữ liệu; từ khóa không khớp có empty state. |
| Phân trang | PASS / UNVERIFIED | PrimeVue paginator, page size 10/20/50; logic filter/count kiểm thử với tập lớn (135 bản ghi trong unit test). Chưa chuyển sang trang 2 bằng API dev vì hiện chỉ có 7 tài khoản; không thêm tài khoản giả để chụp hình. |
| Chi tiết / avatar | PASS | Field UserDto thật; ảnh thật khi có, fallback chữ khi thiếu/lỗi; không mang password/hash/token/OTP vào state Users. |
| Khóa/mở khóa | PASS (H2 + application tests) | Thành công/thất bại, confirmation/cancel, pending, chặn double submit, chỉ áp dụng response xác nhận. Main server OpenAPI đã khai báo PATCH; browser chỉ mở rồi hủy confirmation. |
| Khóa/mở khóa MySQL qua browser | UNVERIFIED | Chủ động không thực hiện theo phê duyệt “test H2; chưa thao tác MySQL thật”. Không coi ảnh confirmation là bằng chứng mutation thành công. |
| ADMIN / USER / anonymous | PASS | H2 integration: ADMIN được phép; USER/anonymous bị 403; self/ADMIN target bị cấm. Browser API thật: ADMIN đọc được; tab không có phiên bị chuyển về login. |
| Session safety | PASS | Suspend thu hồi hai phiên; login bị từ chối; unlock không phục hồi token cũ; legacy suspended session cũng bị revoke. Frontend bỏ late response của tài khoản cũ và xóa cache khi logout/đổi phiên/mất quyền. |
| Loading / empty / error / retry | PASS / FIXED | Browser kiểm tra loading với network latency, mất mạng và retry. Lỗi Dashboard dừng skeleton, hiển thị “—”, không bịa số 0. |
| UI / keyboard / responsive | PASS / FIXED | #2563EB được đo từ computed style; logo Cirvia; desktop 1440px, tablet 768px, mobile cards 390px không tràn trang; Enter mở detail, Escape hủy dialog. Sửa ô lọc trạng thái trống nhãn ban đầu. |
| Đồng thời refresh/mutation | FIXED | Application chặn chạy chồng hai thao tác để phản hồi danh sách cũ không ghi đè trạng thái đã xác nhận; có regression test. |
| Build / tests | PASS | Build production + TypeScript; 18 Vitest; 14 backend test. |

**FAIL:** không còn lỗi được xác minh chưa sửa trong phạm vi kiểm thử. **BLOCKED:** không còn API/policy chờ duyệt cho phạm vi T22; mutation MySQL nằm ngoài quyền thử hiện tại. Không tuyên bố đã nghiệm thu mutation trên DB dev hoặc điều hướng trang 2 bằng dữ liệu thật.

## Hợp đồng đã xác minh

| Method / endpoint | Quyền / DTO | Consumer |
|---|---|---|
| POST `/api/v1/auth/login` | AuthResponse/JWT hiện có; UI yêu cầu ADMIN | Login sẵn có, đã đăng nhập API thật trước/sau điều hướng |
| GET `/api/v1/auth/me` | Phiên hợp lệ, UserDto hiện có | Guard và current admin identity hiện có |
| POST `/api/v1/auth/logout` | Thu hồi phiên hiện có | Logout hiện có; layout ẩn nội dung ngay khi bắt đầu |
| GET `/api/v1/admin/users` | ADMIN; **toàn bộ UserDto[]**, không paging/search phía server | Dashboard, Users, chi tiết; lọc/phân trang cục bộ trên tập đầy đủ |
| PATCH `/api/v1/admin/users/{id}/status` | ADMIN; `{status: ACTIVE\|SUSPENDED}` → UserDto; chỉ target USER | API/policy được duyệt trong ADR 0024; H2 integration + application tests |
| GET `/v3/api-docs` | OpenAPI hiện có của server đang chạy | Xác định PATCH đã triển khai; thiếu capability không giả thành công |

Backend giữ security matcher ADMIN hiện có, bổ sung kiểm tra tại service. Không sửa cấu trúc DB/Flyway. `AdminUserService` dùng row lock hiện có và service Auth thu hồi phiên trong cùng transaction. Endpoint không thay role/email/password. Request lặp trạng thái hiện tại là no-op.

## File và component

- Dashboard: `web-admin/src/features/dashboard/presentation/views/DashboardView.vue`, README của feature.
- Users mới: `features/users/domain/admin-user.ts`, `data/admin-users-api-repository.ts`, `application/admin-users-state.ts`, `application/use-admin-users.ts`, `presentation/views/UsersView.vue`, `presentation/components/UserStatusTag.vue`, `presentation/user-formatters.ts`, README (đều dưới `web-admin/src`).
- Dùng chung: `web-admin/src/shared/components/{NavBar,UserAvatar,AdminLoadError}.vue`, `shared/styles/{main.css,admin-preset.ts}`, `shared/assets/cirvia_logo.png` (copy nguyên logo hiện có).
- Lắp ghép: `web-admin/src/main.ts`, `src/app/{layouts/AdminLayout.vue,router/index.ts}`, `src/core/config/env.ts`, `.env.example`, `src/features/auth/presentation/views/LoginView.vue` (không prefill mật khẩu/demo hints ở API mode; chống submit lặp).
- Backend: `AdminUserController.java`, `AdminUserService.java`, `UpdateUserStatusRequest.java`; thêm helper thu hồi phiên vào `AuthService.java` theo policy đã duyệt.
- Test: `web-admin/tests/t22-users.test.ts`, `backend/src/test/java/vn/cirvia/users/AdminUserManagementIntegrationTest.java`.
- Contract/quyết định: `project/contracts/openapi.yaml`, [ADR 0024](../decisions/0024-t22-admin-account-status-proposal.md).

Tái sử dụng auth repository/store/guard, shared HTTP client, UserDto, users.status, UserLockService và cơ chế user_sessions hiện có. PrimeVue Button, DataTable, Column, Paginator, Select, InputText, Dialog, Avatar, Tag, Message, Skeleton. Không nâng dependency, không đổi package/lockfile, CI, rule hay guard kiểm tra. Không sửa Flutter hoặc triển khai T23.

## Kiểm tra thực sự đã chạy

- `npm.cmd run build`: **PASS** (`vue-tsc && vite build`, Vite 6.4.5). Lazy-load Users để tách chunk: entry khoảng 442.62 kB, Users khoảng 437.86 kB, không còn cảnh báo một chunk lớn của lần build đầu.
- `npm.cmd test -- --run tests/t22-users.test.ts tests/auth.test.ts`: **18 PASS**, 0 fail; gồm 14 test T22 và 4 test auth sẵn có. Mock repository/HTTP chỉ dùng trong unit test, không phải dữ liệu UI nghiệm thu.
- Maven offline, profile test/H2 in-memory, Flyway disabled, selectors `AdminUserManagementIntegrationTest,AuthFlowTest,AccountSessionSafetyIntegrationTest`: **14 PASS**, 0 failure/error/skip, BUILD SUCCESS. Không chạy lại backend suite sau các sửa presentation/application cuối.
- Chrome CDP trên profile E: API mode, full-dataset count comparison, list/detail/confirmation cancel, search/status/empty, loading, network error/retry, guard, empty login credentials, keyboard, responsive. Kết quả có trong [browser-checks.json](assets/t22/browser-checks.json), [final-smoke.json](assets/t22/final-smoke.json); không có uncaught runtime error.
- `git diff --check` các file T22: exit 0; chỉ cảnh báo chuẩn hóa CRLF/LF của Git, không sửa rộng định dạng.
- So SHA-256 với 366 file baseline đầu T22: 13 file source/tài liệu feature hiện có thay đổi, giới hạn ở Web Admin, controller admin, helper Auth và contract đã duyệt (file mới liệt kê riêng ở trên). **0 thay đổi** trong mobile, migration, package/lock, Vite config và security matcher so với baseline. Logo web khớp hash logo gốc. Không reset/xóa/ghi đè thay đổi từ task trước.

Log cục bộ trên E (gitignore): `backend/target/t22/{web-build-final.log,web-tests-final.log,backend-tests.log,source-baseline.json,source-changes.json}`. Diff T22 phải đối chiếu baseline này: worktree có nhiều thay đổi task trước, không được coi toàn bộ `git diff` là T22.

## Ảnh thực tế

- [Trước — Dashboard với API thật](assets/t22/before-dashboard-desktop.png).
- [Sau — Dashboard 1440px](assets/t22/dashboard-api-desktop.png).
- [Users 1440px](assets/t22/users-api-desktop.png).
- [Chi tiết 1440px](assets/t22/user-detail-api-desktop.png).
- [Confirmation 1440px — chỉ mở, không submit](assets/t22/user-status-confirm-api-desktop.png).
- [Empty sau lọc trên dữ liệu thật](assets/t22/users-empty-filter-desktop.png).
- [Tablet 768px](assets/t22/users-api-tablet.png).

`attempt-baseline-mock-not-api.png` là lần chụp nhầm mode trước khi sửa cấu hình chạy; được giữ lại nhưng **loại khỏi bằng chứng API thật**. Ảnh dành cho review nội bộ ADMIN, có email thật được phép hiển thị trong màn quản trị.

## Lưu trữ và bàn giao

Tiếp tục tại `E:\HOCTAP\26-27\DACS4\Cirvia`. Dung lượng E đã kiểm tra lại bằng Win32_LogicalDisk khi chốt, còn khoảng **12.9 GB**. Tiến trình Chrome được đối chiếu đang dùng profile và disk cache trên E. Không dùng số 0 GB từ Get-PSDrive trong sandbox làm số đo thực.

Phương án chạy T22 trên C đã hủy: active Chrome profile `backend/target/t22/chrome-profile`, disk cache `backend/target/t22/browser-cache`, TMP/TEMP `backend/target/t22/tmp`, dependency và toàn bộ evidence hiện dùng trên **E**. Đã khôi phục 242 file dependency thiếu về E và đối chiếu 7076 hash; không đổi package version, không ghi đè file code đã sửa. Không xóa DB, upload hoặc evidence.

Vite review: `http://localhost:5173`, `VITE_DATA_MODE=api`, `VITE_API_BASE_URL=http://localhost:8888/api/v1`; backend IntelliJ của người dùng vẫn giữ nguyên tiến trình. Nếu khởi động lại Vite, đặt hai biến public này trong PowerShell trước `npm.cmd run dev -- --host 127.0.0.1 --port 5173 --strictPort`. Backend mặc định 8080 nếu không có override; không hardcode cổng dev vào component.

Không cần migrate hoặc chạy Flutter Clean/Gradle. Không có bước T23. Nếu sau này cần nghiệm thu end-to-end khóa/mở khóa MySQL, phải xác định tài khoản thử cụ thể và có duyệt riêng trước khi submit mutation; hiện chưa thực hiện bước đó.
