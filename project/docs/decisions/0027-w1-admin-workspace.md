# W1 — Giao diện và dữ liệu Dashboard

Ngày: 18/11/2026. Phạm vi được giao: [W1](../../prompts/webadmin/W1-Cirvia-Admin-Redesign-FINAL-Codex.md), UI/UX và frontend integration trong repository hiện tại.

## Quyết định

Giữ Vue 3, Vite, PrimeVue 4 và kiến trúc view → application → repository → HTTP client. W1 bổ sung `features/dashboard/application/{dashboard-state,use-dashboard}.ts` để điều phối các repository đã có; component chỉ nhận số liệu hoặc gọi application store. Không thêm/sửa API, DTO, repository hiện có, router, auth store, database hoặc migration. Không thay package, lockfile, cấu hình build hay guard.

Shell, PageHeader, MetricCard, RowActions, thumbnail, màu và spacing dùng chung. Sidebar 256px/80px, drawer ở viewport dưới 1024px. Dùng logo gốc; biểu đồ donut và thanh bằng HTML/CSS có nhãn truy cập được và số liệu đọc được bằng chữ. Chưa có chart dependency trong dự án; các biểu đồ đang hỗ trợ không cần thêm thư viện. Không triển khai T25/T26.

## Nguồn dữ liệu thật

| Nội dung | Nguồn và giới hạn |
|---|---|
| Tổng người dùng | Toàn bộ `GET /api/v1/admin/users`, hợp đồng hiện có trả mảng đầy đủ. Gồm USER và ADMIN. |
| Tổng bài viết/bình luận | `totalElements` của `GET /api/v1/admin/posts` và `/admin/comments`, `page=0&size=1`, không lọc trạng thái. Bao gồm các trạng thái hiện có, không đếm một page. |
| PENDING và donut | `ReportsApiRepository.statistics()` đã có: metadata tổng và từng PENDING/REVIEWED/RESOLVED/DISMISSED. Không thay bằng REJECTED. Nếu tổng trạng thái không khớp tổng chung, không vẽ donut và yêu cầu làm mới. Các request hiện tại không phải một snapshot giao dịch nguyên tử. |
| Báo cáo gần đây | Một `GET /admin/reports?page=0&size=50`, không lọc, lấy tối đa 5 dòng đầu. Controller hiện tại sắp `createdAt DESC`; không tự dựng danh sách. Nút mở route Reports hiện có rồi gọi `useReportReview.open(id)`, không thêm query contract hoặc route. |
| Báo cáo theo nội dung | Dùng cùng response tối đa 50 báo cáo, chỉ tổng hợp khi page 0, tối đa một trang, số dòng bằng `totalElements`, ID không trùng. Trên tập lớn hơn: hiện chưa có thống kê tổng hợp; không tự tải các trang tiếp theo. |
| Xu hướng 7/30 ngày | Chưa có API date bucket được xác minh trong OpenAPI runtime. Hiện trạng thái chưa sẵn sàng và bộ chọn khoảng ngày bị vô hiệu hóa; không vẽ đường/số liệu/dates giả. |

Dashboard làm mới khi vào trang hoặc bấm Làm mới. Refresh đồng thời được gộp. Mỗi phần thất bại hiện `—` hoặc trạng thái lỗi, không suy diễn thành số 0. Quyền mất hiệu lực xóa toàn bộ dữ liệu riêng tư; đổi tài khoản/đăng xuất vô hiệu hóa response đến muộn. Thời gian cập nhật là thời điểm client nhận đủ số liệu, chỉ hiển thị khi cả lượt tải thành công.

## Dữ liệu còn thiếu — đề xuất cho task API riêng

Đây là **yêu cầu dữ liệu**, chưa phải endpoint/hợp đồng backend được duyệt.

- Xu hướng: `from`, `to` (ngày bao gồm hai đầu), `timeZone`, `asOf`, `days: [{date, newUsers, posts, comments}]`. Với 7/30 ngày phải có đầy đủ từng ngày, ngày không phát sinh trả 0; số đếm là số nguyên không âm từ toàn bộ tập dữ liệu. Cần chốt ngày theo Asia/Bangkok và phạm vi trạng thái/soft-delete; không coi ngày thiếu là 0. Nên thống nhất đếm bản ghi được tạo trong ngày để phù hợp tên chỉ số.
- Báo cáo theo nội dung ở tập lớn: `total`, `asOf`, `counts: [{targetType: POST|COMMENT, count}]`; trả cả loại có count=0, tổng các loại bằng total, phạm vi toàn hệ thống không giới hạn một page.
- Thống kê trạng thái hiện có dùng được; một response snapshot gồm `total`, `asOf`, `counts: [{state: PENDING|REVIEWED|RESOLVED|DISMISSED, count}]` sẽ tránh sai lệch khi báo cáo thay đổi giữa các request.

Không thêm endpoint phỏng đoán, không dùng mock runtime hoặc đưa fixture vào MySQL để hoàn thiện biểu đồ.

## Xác minh

Test application mới kiểm tra metadata totals, tính đầy đủ của phân bố, không tải vô hạn, số 0 thật, lỗi từng phần, thống kê không nhất quán, gộp refresh, quyền mất hiệu lực và response của phiên cũ. Chạy cùng các test auth/T22–T24; xem kết quả build, browser, ảnh và giới hạn nghiệm thu tại [báo cáo W1](../reports/w1-admin-redesign.md).
