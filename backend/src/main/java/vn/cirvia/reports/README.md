# Reports — T24

Giữ POST `/api/v1/reports` và GET admin list hiện có. Hai API được duyệt trong ADR 0026: GET `/api/v1/admin/reports/{id}`, PATCH `/api/v1/admin/reports/{id}/review`. Controller chỉ delegate DTO; AdminReportService giữ transaction/quyền/lifecycle. Không sửa schema/Flyway.

Review chỉ ADMIN, lấy actor/time từ server, khóa row report và kiểm tra expectedState. PENDING→REVIEWED/DISMISSED; REVIEWED→RESOLVED/DISMISSED. Terminal không reopen. Note tối đa 1000 ký tự, omitted/null giữ lại, blank xóa note. Lưu lần xử lý gần nhất, không có audit trail đầy đủ.

V4 unique reporter–target–state giữ nguyên; slot state đích đã có thì 409, không merge/delete report. Flush trong transaction để race DB rollback. Không xóa/ẩn post/comment hoặc khóa user khi review. Context detail lấy từ association thật, targetText null nếu deleted/không khả dụng.

Tests: AdminReportReviewIntegrationTest (H2), ReportSecurityIntegrationTest có sẵn. ReportReviewBrowserBridgeTest chỉ chạy khi bật `-Dt24.browser=true`, dùng H2 in-memory bắt buộc; không fixture/screenshot H2 giả làm MySQL. MySQL dev chỉ đọc và hủy confirmation theo phê duyệt hiện tại.
