# Dashboard — W1

## Activity analytics (22/11/2026)

Activity card dùng `application/use-dashboard-activity.ts` → `dashboard-activity-state.ts` → `DashboardActivityApiRepository`, endpoint ADMIN chỉ đọc `/admin/dashboard/activity`. Ba chế độ DAY/MONTH/YEAR tương ứng Ngày/Tháng/Năm; không Tùy chỉnh theo chốt mới nhất. Ba series: Bài viết mới, Báo cáo mới, Báo cáo đã xử lý (chỉ RESOLVED/DISMISSED theo reviewed_at).

SVG grouped columns dùng theme tokens sẵn có, không thêm dependency. Zero ranges vẫn có trục và zero bars; loading/error/retry không giữ bar cũ. Store kiểm session/epoch để không dùng response cũ sau đổi filter/account. Bốn KPI, report donuts và recent reports bên dưới giữ nguyên. [Hợp đồng](../../../../project/contracts/dashboard-activity.md), [ADR](../../../../project/docs/decisions/0048-dashboard-activity-analytics.md).

`application/use-dashboard.ts` inject các API repository hiện có vào `dashboard-state.ts`. Bốn KPI là tổng người dùng (mảng đầy đủ), tổng bài viết/bình luận (`totalElements`) và PENDING (thống kê báo cáo). Không đếm một page thành tổng hệ thống; không HTTP trực tiếp trong view.

Donut dùng các trạng thái thực PENDING/REVIEWED/RESOLVED/DISMISSED. Cùng một page tối đa 50 báo cáo cung cấp danh sách gần đây; chỉ tổng hợp POST/COMMENT khi response được chứng minh chứa toàn bộ báo cáo. Không tải thêm vô hạn cho biểu đồ. Placeholder xu hướng 7/30 ngày của W1 đã được thay bằng endpoint/activity card ba chế độ nêu trên; không có trend giả.

Loading có skeleton; lỗi hiện `—` và retry. Session đổi/mất quyền xóa dữ liệu và bỏ response cũ. Component biểu đồ trong `presentation/components` dùng token chung, không thêm dependency.

Xem [quyết định dữ liệu W1](../../../../project/docs/decisions/0027-w1-admin-workspace.md), [báo cáo W1](../../../../project/docs/reports/w1-admin-redesign.md). Thiết kế và nghiệm thu T22 trước W1 vẫn được giữ tại [báo cáo T22](../../../../project/docs/reports/t22-web-admin-dashboard-users.md).
