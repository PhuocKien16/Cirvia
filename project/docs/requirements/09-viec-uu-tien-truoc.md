# 09 Việc làm ưu tiên ngay
1. Rà repo thực tế, AGENTS và quyết định công nghệ. Bộ tài liệu là kế hoạch, không chứng minh source đang có. Giữ nguyên tên đề tài/đề cương đã đăng ký, Web Admin và AI kiểm duyệt.
2. Rà phạm vi 01/02/03; chốt thuật ngữ, phân quyền và hành vi ẩn/xóa/hạn chế. Ghi các quyết định còn mở; không tự coi dự kiến là quyết định đã duyệt.
3. Thiết kế màn hình lõi, ERD và OpenAPI. Chốt auth, media, AI khả thi và toolchain; chuẩn bị adapter cần thiết cho lõi, ghi ranh giới nâng cấp.
4. Bootstrap từng ứng dụng; build được, API health và MySQL kết nối được. Không xây toàn bộ bằng một prompt.
5. Làm auth/profile, rồi một lát cắt bài viết end-to-end. Tiếp tục comment/like/report/admin, AI, thông báo/khiếu nại theo tài liệu 06.
6. Kiểm thử và sửa lõi đến G-A; lưu baseline. Sau đó B1 chat cơ bản, B2 gọi thoại, rồi mới xem backlog mở rộng.
## Cách tập trung
Mỗi lần chỉ giao một task có đầu ra và tiêu chí nghiệm thu. Dùng trạng thái Chưa làm/Đang làm/Chờ kiểm thử/Hoàn thành/Bị chặn. Cuối tuần ghi kết quả thực tế, điều chỉnh lịch còn lại. Nếu trễ, nêu tác động cụ thể; không bỏ chức năng đã cam kết hoặc bỏ kiểm thử để đánh dấu kịp lịch.
## Phạm vi chat phải hoàn thành ở B1
Bắt đầu từ hồ sơ; một hội thoại mỗi cặp; danh sách có tin cuối/thời gian/chưa đọc; text realtime; lịch sử phân trang; đang gửi/đã gửi/lỗi/đã đọc; retry không trùng; offline/reconnect đồng bộ; ảnh cơ bản có quyền truy cập; chặn và báo cáo một tin; kiểm tra membership trên mọi đường truy cập. Không gắn nhãn đã nhận nếu không có ACK từ thiết bị nhận.
Chat là cam kết giai đoạn sau, không phải tùy hứng nếu còn thời gian. Lịch 9 tuần đang dành cho lõi; nếu hạn nộp bao gồm cả B, phải phân bổ lại theo hạn thực tế. Không coi gọi thoại là một phần đã có khi chỉ làm chat.
