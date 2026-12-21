# W1 — Cirvia Admin Redesign

Ngày 18/11/2026. **W1 COMPLETE trong phạm vi frontend được giao.** Giao diện và phần tích hợp dữ liệu được hỗ trợ đã hoàn thành. Xu hướng theo ngày có trạng thái chưa sẵn sàng đúng quy định W1; yêu cầu dữ liệu còn thiếu được ghi riêng, chưa triển khai backend/T25/T26.

## Giao diện theo trang

| Phần | Thay đổi |
|---|---|
| Shell | Sidebar navy 256px, thu gọn 80px, nhóm điều hướng đúng route hiện có; chức năng chưa triển khai không có link giả. Drawer trên màn dưới 1024px, focus/Escape hoạt động. Logo gốc giữ nguyên. Topbar 72px/64px có breadcrumb, avatar/tên ADMIN thật, menu đăng xuất. |
| Design system | Electric Blue #2563EB, nền sáng, token dùng chung, card radius 16px, shadow nhẹ, heading 24–26px, nội dung và label dễ đọc. PageHeader, MetricCard, RowActions và thumbnail dùng chung. Badge success/warning/danger đúng ý nghĩa; focus ring và reduced motion. |
| Dashboard | Bốn KPI theo yêu cầu; donut trạng thái, thanh theo loại khi dữ liệu đầy đủ; báo cáo gần đây mở đúng detail Reports. Refresh, skeleton, lỗi/retry, dữ liệu phiên cũ được xử lý tại application store. |
| Users | Toolbar tìm tên/email/ID và trạng thái; bảng desktop, thẻ trên mobile, avatar/role/status/ngày tham gia, menu thao tác có nhãn. Giữ tìm kiếm, sort, paging, chi tiết, bảo vệ ADMIN/self, xác nhận khóa/mở khóa T22. |
| Posts | Bảng có thumbnail an toàn, số ảnh thật, preview, tác giả, trạng thái, ngày và menu chi tiết/bình luận/xóa. Search, filter, paging, detail và confirm T23 giữ nguyên. Không thêm thao tác ẩn. |
| Comments | Cùng hệ thống bảng/filter/menu, giữ post reference, parent/reply, detail nội dung dài và confirm xóa đúng phạm vi. |
| Reports | KPI và hàng đợi, reporter với avatar chữ từ tên thật, loại nội dung/lý do/trạng thái/thời gian/người xử lý khi có. Giữ semantics REVIEWED/RESOLVED/DISMISSED, note, confirm, conflict và mất quyền T24. |

## Biểu đồ và tính đúng của dữ liệu

Trong lượt kiểm tra API thật: **7 người dùng, 8 bài viết, 21 bình luận, 1 PENDING**. Đã đối chiếu UI với API, không dùng fixture/mock runtime.

| Thành phần | Kết quả và nguồn |
|---|---|
| KPI | Users từ mảng đầy đủ `/admin/users`; Posts/Comments từ `totalElements` của request size=1; PENDING từ thống kê báo cáo hiện có. Tổng nội dung gồm mọi trạng thái được API trả về, đã ghi nhãn tương ứng. |
| Donut | Đã triển khai cho PENDING/REVIEWED/RESOLVED/DISMISSED, dùng count toàn hệ thống. Kiểm tra tổng trước khi vẽ, có empty/error/loading, legend và nhãn truy cập được. |
| Thanh POST/COMMENT | Đã triển khai. Chỉ tổng hợp khi response page 0 tối đa 50 dòng được chứng minh chứa toàn bộ tập, không trùng ID. Tập thật hiện có POST=1, COMMENT=0. Nếu còn trang khác, hiện chưa có tổng hợp và không tải vô hạn. |
| Báo cáo gần đây | Có API thật sắp createdAt DESC; lấy tối đa 5 dòng từ cùng request hữu hạn. Điều hướng tới Reports và mở detail bằng application store hiện có. |
| Đường xu hướng 7/30 ngày | **Chưa có API dữ liệu ngày đầy đủ**. Hiện thông báo chưa sẵn sàng, vô hiệu hóa bộ chọn ngày; không dựng đường, ngày hoặc tăng trưởng giả. |

Không thêm chart dependency. Các biểu đồ hiện có dùng HTML/CSS và token chung. Yêu cầu dữ liệu cho task API riêng:

- Xu hướng: `from`, `to`, `timeZone`, `asOf`, `days: [{date, newUsers, posts, comments}]`; đủ tất cả ngày trong 7/30 ngày, số nguyên không âm, ngày không phát sinh trả 0, chốt phạm vi trạng thái và timezone.
- Loại báo cáo cho tập lớn: `total`, `asOf`, `counts: [{targetType: POST|COMMENT, count}]`, phạm vi toàn hệ thống và tổng các loại khớp total.
- Thống kê trạng thái hiện tại dùng được nhưng gồm nhiều request; response snapshot `total`, `asOf`, `counts: [{state, count}]` sẽ tránh sai lệch lúc review đồng thời.

Các shape trên là yêu cầu dữ liệu, chưa phải endpoint được duyệt. Chi tiết nguồn, giới hạn và kiến trúc: [ADR W1](../decisions/0027-w1-admin-workspace.md).

## Kiểm tra thực sự đã chạy

| Lệnh / kiểm tra | Kết quả |
|---|---|
| `npm.cmd test -- --run` từ web-admin | **73/73 PASS**, 7 files: 60 auth/T22–T24 hiện có và 13 test application Dashboard mới. |
| `npm.cmd run build` từ web-admin | **PASS**, vue-tsc và Vite 6.4.5, exit 0. Có cảnh báo một chunk JS khoảng **501.76 kB** minified (137.77 kB gzip); không đổi giới hạn cảnh báo, router hoặc Vite config để giấu cảnh báo. |
| `node backend/target/w1/browser-regression.mjs` | **PASS**, Chrome CDP với API MySQL dev thật. KPI, refresh, recent→detail, sidebar collapse, Users search/status/detail/protected/lock cancel; Posts search/paging/keyboard/detail/delete cancel; Comments filter/validation/detail/delete cancel; Reports filter/target không khả dụng/review và dismiss cancel. |
| Cùng browser regression | **25/25** tổ hợp: Dashboard/Users/Posts/Comments/Reports tại 1440, 1280, 1024, 768, 390px, không body overflow hoặc data error. Drawer giữ focus, Escape và route hoạt động. Mất mạng hiện `—`, retry khôi phục số liệu; không suy diễn lỗi thành số 0. Logout và guest guard đạt. |
| `node backend/target/w1/browser-responsive-final.mjs` | **PASS** sau điều chỉnh độ ưu tiên theme: kiểm tra lại 25 tổ hợp và computed style; primary #2563EB, sidebar #0F172A, button 13px, tag 12px. Khi logout bị trì hoãn, nội dung ẩn, sidebar inert, nút điều hướng disabled, sau đó phiên được xóa. |
| `node backend/target/w1/browser-mobile-final.mjs` | **PASS** sau sửa Users mobile: desktop/tablet chỉ bảng, 390px chỉ thẻ; detail và menu mobile hoạt động, drawer/focus/Escape đạt. Đã chụp lại ảnh Users 390px và drawer. |
| Kiểm tra diff/phạm vi | Đối chiếu SHA-256 với 1.739 file đầu W1; **0 thay đổi vùng bảo vệ**: backend, mobile, API contracts, core/config, auth, router, main.ts, package/lockfile, Vite, CI, scripts/guard và logo. Kiểm tra whitespace trên các file W1. |

Các lỗi harness đầu lượt đã được sửa và chạy lại: matcher không có trong Vitest 2, Select chọn bằng mousedown, Menu cần kích hoạt link bên trong, CDP Enter cần focus/text đúng và chờ dialog xác nhận đóng. Không đổi expected/snapshot hoặc logic nghiệp vụ để vượt kiểm tra. Visual QA phát hiện và sửa độ ưu tiên CSS PrimeVue ghi đè font/màu badge và display của bảng Users trên mobile.

Browser request monitor xác nhận **chỉ GET/OPTIONS với `/api/v1/admin/**`**. Đăng nhập/đăng xuất dùng tài khoản dev hợp lệ đã được tài liệu dự án cung cấp; không lưu/log password, token hoặc OTP trong bằng chứng. Chrome profile/cache, TMP/TEMP và log kiểm tra nằm trên **E**, không chuyển sang C. Browser QA riêng đã được đóng khi chốt.

## Giới hạn và kiểm thử chưa thực hiện

- Không submit khóa/mở khóa, DELETE nội dung hoặc review/dismiss trên MySQL dev. Các dialog đã mở/hủy; test application T22–T24 đã chạy. Không tuyên bố nghiệm thu mutation MySQL hoặc chạy lại integration H2/backend/mobile trong W1.
- Users/Reports dữ liệu thật hiện chưa đủ để nghiệm thu page 2; không thêm dữ liệu giả. Posts page 2 được kiểm tra với size=5; logic paging/state vẫn có test hiện có.
- Chưa có biểu đồ xu hướng thực và chưa có tổng hợp loại báo cáo độc lập cho tập hơn 50 báo cáo; giao diện xử lý đúng giới hạn này. API bổ sung thuộc task riêng.
- Cảnh báo bundle 501.76 kB còn tồn tại; build thành công. Không còn lỗi chức năng được phát hiện trong phạm vi kiểm tra đã ghi ở trên.

## File thay đổi chính xác

10 file hiện có so với đầu W1:

1. `web-admin/src/app/layouts/AdminLayout.vue`
2. `web-admin/src/shared/components/NavBar.vue`
3. `web-admin/src/shared/styles/main.css`
4. `web-admin/src/shared/components/ContentTable.vue`
5. `web-admin/src/features/dashboard/presentation/views/DashboardView.vue`
6. `web-admin/src/features/dashboard/README.md`
7. `web-admin/src/features/users/presentation/views/UsersView.vue`
8. `web-admin/src/features/posts/presentation/views/PostsView.vue`
9. `web-admin/src/features/comments/presentation/views/CommentsView.vue`
10. `web-admin/src/features/reports/presentation/views/ReportsView.vue`

13 file mới:

1. `web-admin/src/shared/components/AdminSidebar.vue`
2. `web-admin/src/shared/components/PageHeader.vue`
3. `web-admin/src/shared/components/MetricCard.vue`
4. `web-admin/src/shared/components/RowActions.vue`
5. `web-admin/src/shared/components/ContentThumbnail.vue`
6. `web-admin/src/features/dashboard/application/dashboard-state.ts`
7. `web-admin/src/features/dashboard/application/use-dashboard.ts`
8. `web-admin/src/features/dashboard/presentation/components/ChartState.vue`
9. `web-admin/src/features/dashboard/presentation/components/ReportStatusChart.vue`
10. `web-admin/src/features/dashboard/presentation/components/ReportTargetChart.vue`
11. `web-admin/tests/w1-dashboard.test.ts`
12. `project/docs/decisions/0027-w1-admin-workspace.md`
13. `project/docs/reports/w1-admin-redesign.md`

Các ảnh mới nằm trong thư mục `project/docs/reports/assets/w1/` bên dưới. Artifact/log/scripts QA cục bộ được Git ignore tại `backend/target/w1/`: `web-build-final.log`, `web-tests-final.log`, `browser-regression.json`, `browser-responsive-final.json`, `browser-mobile-final.json`, `openapi-supported-data.json`, `source-baseline.json`, `source-changes.json`. Baseline này chỉ đối chiếu phạm vi W1, không thay baseline hoặc script của UI guard. Không reset, stage, commit hoặc ghi đè thay đổi task trước.

## Ảnh trước/sau

- Dashboard desktop: [trước](assets/w1/before-dashboard-1440.png), [sau](assets/w1/after-dashboard-1440.png).
- Users desktop: [trước](assets/w1/before-users-1440.png), [sau](assets/w1/after-users-1440.png).
- Posts desktop: [trước](assets/w1/before-posts-1440.png), [sau](assets/w1/after-posts-1440.png).
- Comments desktop: [trước](assets/w1/before-comments-1440.png), [sau](assets/w1/after-comments-1440.png).
- Reports desktop: [trước](assets/w1/before-reports-1440.png), [sau](assets/w1/after-reports-1440.png).
- Dashboard compact: [trước 390px](assets/w1/before-dashboard-390.png), [sau 390px](assets/w1/after-dashboard-390.png), [sau 768px](assets/w1/after-dashboard-768.png).
- Mobile: [Users dạng thẻ](assets/w1/after-users-390.png), [Posts cuộn trong bảng](assets/w1/after-posts-390.png), [Reports](assets/w1/after-reports-390.png), [drawer điều hướng](assets/w1/after-mobile-navigation.png).
- Chi tiết: [người dùng](assets/w1/after-user-detail.png), [bài viết](assets/w1/after-post-detail.png), [bình luận](assets/w1/after-comment-detail.png), [báo cáo](assets/w1/after-report-detail.png).

Đã xem trực tiếp ảnh Dashboard, Users desktop, Posts, Users mobile và drawer sau chỉnh sửa. Ảnh dùng dữ liệu quản trị thật cho review nội bộ. Không có ảnh giả kết quả mutation.

Web local: `http://localhost:5173`, chế độ API thật, backend hiện tại `http://localhost:8888`. Tiến trình backend của người dùng và cấu hình sửa lỗi đăng nhập trước W1 được giữ nguyên. Dừng tại W1.
