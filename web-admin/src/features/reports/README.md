# Reports — T24

Route `/reports` trong layout/guard T22–T23. View → `useReports` → `ReportsApiRepository` → shared HTTP client; không HTTP trong Vue component.

Hợp đồng hiện có: GET `/api/v1/admin/reports?state&page&size`, Spring Page<ReportResponseDto>, size 1–50. Chỉ filter state được hỗ trợ ở server; type/reason trên UI **chỉ lọc trang đang tải** và được ghi nhãn rõ. KPI lấy totalElements từ 5 query size=1 (all và 4 state); không suy tổng từ số rows một page. Tìm kiếm toàn hệ thống chưa có, không tạo control giả.

State thật: PENDING, REVIEWED, RESOLVED, DISMISSED. Chi tiết dùng GET `/api/v1/admin/reports/{id}` để lấy report mới nhất và targetPostId/targetVisibility/targetText; nội dung deleted/không khả dụng có fallback, COMMENT mở được bài liên quan hoặc Comments theo postId qua T23. Reviewer ID/date/note chỉ hiện dữ liệu server, không tạo history giả.

PATCH `/api/v1/admin/reports/{id}/review` theo [ADR 0026 đã duyệt](../../../../project/docs/decisions/0026-t24-report-review-proposal.md): PENDING→REVIEWED/DISMISSED, REVIEWED→RESOLVED/DISMISSED. Server cấp reviewer/time, note ≤1000 ký tự; terminal không reopen. Confirmation, pending guard, Toast chỉ sau response xác nhận; 409 refetch/explain; mạng lỗi giữ draft và yêu cầu làm mới trước retry. In-flight list/KPI cũ không ghi đè dữ liệu sau review. Thiếu capability OpenAPI thì không bật action.

Không tự xóa/ẩn nội dung hoặc khóa tài khoản. V4 unique reporter–target–state được giữ, conflict trả 409, không merge/delete report. Mutation chỉ test H2 theo duyệt; MySQL chỉ GET và hủy confirmation. Xem [báo cáo T24](../../../../project/docs/reports/t24-web-admin-reports.md).
