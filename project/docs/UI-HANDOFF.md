# Bàn giao thiết kế
Mỗi màn hình: mã chức năng; ảnh/link Figma/Stitch; hành vi nút; dữ liệu props/viewmodel; loading/empty/error/forbidden; phạm vi file được sửa; kiểm thử.
Không đưa cả mã export Figma vào để thay App/router/package. Chuyển thiết kế thành component trong cấu trúc hiện có. Web dùng PrimeVue theo theme chung; mobile dùng widget/theme chung.
Khi chưa có API: inject mock repository từ composition root bằng task integration riêng; UI task dùng interface đã có. Chế độ mock phải hiển thị rõ, không fallback âm thầm khi server lỗi, không fake đăng nhập/role.
