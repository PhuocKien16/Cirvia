# 0048 — Dashboard activity analytics, ba chế độ

Ngày 22/11/2026 (UTC+07). Owner phê duyệt integration Backend/MySQL/Vue, và chốt ba lựa chọn Ngày/Tháng/Năm. Không triển khai Tùy chỉnh, không coi đây là khởi động T33.

Dashboard cũ chỉ có placeholder và hai nút disabled, chưa có time-series endpoint. Thay đúng nội dung activity card bằng grouped column SVG có tooltip/keyboard focus, ba series xanh/amber/green dùng token hiện có. Giữ layout grid, KPI, sidebar/header, donut, router, auth, global theme và toàn bộ mobile/FCM. Không thêm chart dependency hoặc đổi package/lockfile.

Thêm module read model `dashboard`: controller → service (calendar/validation/snapshot) → repository SELECT COUNT. Repository không gọi repository nghiệp vụ khác, chỉ đọc cột định danh/thời điểm/trạng thái cần cho reporting. Không thay business service, auth, moderation hay appeals. Frontend qua repository/composable được inject; view không gọi HTTP.

Resolution semantics đã kiểm `AdminReportService.review`: PENDING→REVIEWED/DISMISSED; REVIEWED→RESOLVED/DISMISSED; final không chuyển tiếp. Vì reviewed_at được ghi ở mỗi transition, chỉ RESOLVED/DISMISSED là final và có thể bucket ổn định theo reviewed_at. REVIEWED không phải đã xử lý cuối cùng. Thiếu timestamp final thì metric đó unavailable/null; không lấp bằng created_at/updated_at hay 0.

ZoneId Asia/Ho_Chi_Minh + khoảng nửa mở; date/month/year strict, zero-fill theo calendar, leap years và Dec→Jan. SQL UTC text giữ microsecond theo convention hiện có. Kỳ có offset cố định dùng grouped date-part SQL một lượt/metric; `ZoneRules.nextTransition` phát hiện cả thay đổi nằm trong bucket, fallback derived table boundary giữ đúng lịch/DST mà không cần timezone tables trong MySQL.

Tối đa 31 bucket trong lịch hiện tại, bốn SELECT/response, repeatable-read snapshot. Index hiện có: posts.created_at, reports.created_at và reports.state; reviewed_at chưa có index riêng. Dữ liệu local kiểm được 14 posts/3 reports, không có bằng chứng cần migration mới; không tự ALTER bảng hoặc sửa applied Flyway. Nếu dữ liệu tăng lớn, cần đo EXPLAIN/latency và bổ sung index bằng migration mới theo chính sách.

Web store độc lập với Dashboard KPI hiện có, bỏ response cũ theo epoch/session/filter, clear bars khi loading/error/logout, coalesce refresh và retry. Response validation kiểm mode/calendar/bounds/counts/thứ tự/bucket count; không có fallback dữ liệu mock.

Kiểm chứng: H2 fixtures/fixed clock và workflow report tests; SQL read-only trên MariaDB local qua MySQL driver, HTTP ADMIN thực đối chiếu nguồn/API timestamps; Web tests, typecheck/build, browser screenshot ba mode/zero/tooltip/responsive khi môi trường cho phép. Kết quả thực tế và giới hạn nằm trong [báo cáo](../../../docs/testing/DASHBOARD_ACTIVITY_ANALYTICS_REPORT.md). Không dùng MariaDB PASS thay chứng cứ Oracle MySQL 8 hoặc giả PASS từ mock.

Rollback chỉ cần revert source của module/card mới; không có rollback DB, không đụng FCM hay cache Android.
