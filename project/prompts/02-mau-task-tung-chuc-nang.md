# Mẫu giao task
Chức năng: [ID trong 01]. Mục tiêu: [hành vi]. Phạm vi file/module: [liệt kê]. Điều kiện đầu vào: [task phụ thuộc].
Đọc quyền/luồng/API liên quan. Đối chiếu repo rồi triển khai lát cắt nhỏ từ dữ liệu/API tới UI nếu task yêu cầu. Giữ API và dữ liệu của phần đã hoàn thành; không refactor module không liên quan. Áp dụng 08. Migration mới nếu cần, không reset DB.
Nghiệm thu: [happy path, lỗi dữ liệu, quyền sai, concurrency nếu có]. Chạy kiểm tra phù hợp và hồi quy các điểm tích hợp bị ảnh hưởng. Báo file sửa, test thực tế và điều chưa kiểm tra. Chỉ cập nhật trạng thái theo bằng chứng.
