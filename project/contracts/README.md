# Hợp đồng
openapi.yaml chỉ định nghĩa health để bootstrap. Chưa có endpoint auth/posts/moderation đã chốt. Trước khi thêm feature phải mô tả request/response, quyền, mã lỗi, phân trang và quy tắc nghiệp vụ; review rồi triển khai client/server cùng hợp đồng.
Không sinh API nghiệp vụ từ UI hoặc dựa vào entity JPA. Schema domain/UI có thể khác DTO; mapper xử lý ở data layer.
