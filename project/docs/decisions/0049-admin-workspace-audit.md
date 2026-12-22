# 0049 — Cirvia Admin 2.0, tổng hợp số liệu, nhật ký và phiên quản trị

T34 tiếp nối ADR 0002, 0027, 0044, 0045 và 0048. Phạm vi gồm Web Admin, API quản trị Spring Boot, migration V21 và kiểm thử. Hợp đồng người dùng trên Flutter được giữ nguyên.

## Không gian quản trị

Vue 3 và PrimeVue 4 dùng chung AdminLayout, AdminSidebar, NavBar, PageHeader, MetricCard, AdminIcon (Lucide), AdminDetailDrawer và AdminTimeline. Preset Aura và CSS dùng cùng lớp dark-theme. Chỉ tùy chọn giao diện được lưu lâu dài. Các màn hình dùng composable hoặc Pinia và repository. Tính năng Audit chỉ đọc, dùng phân trang phía máy chủ. Chế độ mock bị chặn trên bản production.

## Số liệu và quy trình

GET /api/v1/admin/dashboard/summary trả số liệu tài khoản, nội dung, báo cáo, khiếu nại và AI cho Dashboard và thanh điều hướng. GET /api/v1/admin/reports/statistics nhóm theo trạng thái và loại đối tượng trên toàn bộ tập báo cáo. Giới hạn 50 dòng của API danh sách không ảnh hưởng tổng số. Thống kê khiếu nại dùng GET /api/v1/admin/appeals/statistics. Trạng thái khả dụng đi kèm số liệu của các module phụ thuộc schema. Biểu đồ hoạt động vẫn theo ADR 0048.

Danh sách báo cáo nhận thêm targetType, reason và q. Tìm kiếm văn bản áp dụng cùng điều kiện nội dung đã xóa và bài viết cha như phần xem chi tiết. Danh sách khiếu nại nhận thêm targetType và q. Chỉ DTO quản trị có thông tin người xử lý và ghi chú nội bộ. AI chỉ quan sát. Quyết định khôi phục khi chấp nhận khiếu nại, kiểm tra phiên bản, nguồn và nội dung cha, lưu thông báo và gửi push tuân theo luồng hiện hữu.

## Nhật ký

Flyway V21 thêm admin_audit_events cùng khóa ngoại và chỉ mục. Trước khi triển khai vào cơ sở dữ liệu đang dùng, kiểm tra flyway_schema_history và xác minh bản sao lưu ở ngoài Git. Không chạy lại migration đã áp dụng. Nếu quay lại bản ứng dụng trước, giữ bảng và dữ liệu đã ghi.

AdminAuditService.record yêu cầu transaction sẵn có (MANDATORY). Bản ghi được commit hoặc rollback cùng thay đổi tài khoản, nội dung, báo cáo, khiếu nại hoặc yêu cầu phân tích lại. Sự kiện lưu tham chiếu nghiệp vụ, chuyển trạng thái, lý do đã lọc và thời gian. Không sao chép nội dung bài, tin nhắn hay ghi chú nội bộ vào nhật ký.

GET /api/v1/admin/audit-events, /{eventKey} và /export yêu cầu ADMIN. AuditReadRepository ghép sự kiện mới với các quyết định cũ có bằng chứng từ reports, enforcement_decisions, content_appeal_events và moderation_admin_requests. Loại trùng theo liên kết nghiệp vụ trước khi lọc. Chỉ có thể khôi phục lần xét duyệt cuối được lưu của báo cáo cũ. Không suy diễn trạng thái trước nếu thiếu. Bộ lọc thời gian dùng ISO 8601, tính từ mốc đầu đến trước mốc cuối. Từ khóa tìm theo mã, hành động, loại, người thực hiện và lý do đã lọc của bản ghi V21. Không tìm trong lý do lịch sử thô. SQL phân trang tối đa 50 dòng, CSV tối đa 1000 dòng và bảo vệ ô có thể được hiểu là công thức.

## Phiên và phân quyền

Backend thực thi vai trò ADMIN. Web dùng token trong sessionStorage và xóa khóa token cũ ở localStorage. Khi tải lại, kiểm tra /auth/me trước khi hiển thị dữ liệu. Client xử lý 401 và 403 kèm X-Cirvia-Auth-Error bằng SESSION_REQUIRED như phiên hết hạn, trừ yêu cầu đăng nhập và đăng xuất. CORS cho phép đọc header này. 403 thông thường báo thiếu quyền. Mất mạng khi xác minh chặn truy cập cho đến khi xác minh được.

Khi đổi phiên, client bỏ phản hồi cũ và xóa dữ liệu của phiên trước. Đăng xuất xóa trạng thái cục bộ trước, gửi token vừa thu hồi khỏi client một lần tới /auth/logout. Nếu mất mạng thì không thể xác nhận thu hồi trên máy chủ. Chuyển hướng sau đăng nhập chỉ cho phép đường dẫn quản trị nội bộ.

## Kiểm tra

Workflow structure.yml giữ kiểm tra cấu trúc, bổ sung Maven với profile test trên H2 và Web Admin với npm ci, vue-tsc, Vitest và Vite. AdminT34IntegrationTest kiểm tra quyền, phân trang, 65 báo cáo, rollback và luồng khiếu nại. t34-admin.test.ts kiểm tra phản hồi cũ, đăng xuất, bộ lọc và dữ liệu hiển thị. Kiểm tra Flyway trên schema MySQL hoặc MariaDB cô lập riêng vì H2 không chạy chuỗi migration sản xuất.
