# Kiến trúc
Một repository chứa ba ứng dụng độc lập. Không chia microservice.

Web: view/component → composable → repository interface → API repository → core/http.
Mobile: screen/widget → controller → repository interface → API repository → core/network.
Backend: controller → service → repository → MySQL. DTO ở ranh giới API; không trả entity JPA trực tiếp.
Backend tích hợp Cloudinary và AI; client không giữ secret. Kết quả AI gắn phiên bản nội dung; quyết định kiểm duyệt do admin.

## Trách nhiệm
web-admin/src/app: lắp ghép route, plugin, dependency, layout. features: từng nghiệp vụ. shared: thành phần dùng từ hai feature trở lên. core: HTTP/config/error.
mobile/lib/app: bootstrap/router/dependency. features: presentation, domain, data. core: network/config/error. shared: widget/theme.
backend: package theo nghiệp vụ. Module gọi service công khai của module khác, không truy cập repository module khác trực tiếp. common chỉ chứa kỹ thuật dùng chung.
contracts: nguồn hợp đồng API được chốt. Generated clients nếu có nằm contracts/generated và không chỉnh tay. Không bắt buộc dùng codegen ở bản đầu.

## Phạm vi v1
Một bảng tin, USER/ADMIN; bài văn bản tối đa 5 ảnh theo D6A (giữ tương thích bài một ảnh cũ), bình luận và thích; báo cáo, kiểm duyệt, khiếu nại; phân tích văn bản và quy tắc spam. D5 đã thống nhất bình luận inline; D6A không thay cấu trúc thread. Không chat/video/group/recommendation engine.

## Trình tự hoàn thiện
Bootstrap → chốt xác thực/API → auth → hồ sơ/bài viết → tương tác → báo cáo/admin → AI → khiếu nại → kiểm thử/bàn giao.
Đừng tạo hàng loạt class rỗng hoặc TODO giả. README tại feature xác định nơi thêm file khi triển khai.
