# Prompt khởi động cho Antigravity
Bạn đang làm Cirvia. Đọc AGENTS.md hiện có, docs/requirements/00-doc-truoc.md, 08 và 09; rà source trước khi sửa. Đường dẫn project/ trong gói là thư mục để chép nội dung vào repo, không tự di chuyển cây repo.
Giữ phạm vi cộng đồng, kiểm duyệt AI và Web Admin. Chỉ chuẩn bị ranh giới cho chat/calls; triển khai chúng sau G-A. Không tạo SDK/chat schema/UI placeholder lúc làm lõi. Stack chưa chốt phải ghi điểm cần quyết định; không tự chuyển framework hiện hữu.
Trước tiên đối chiếu tài liệu với repo, nêu xung đột và đề xuất task nhỏ tiếp theo. Nếu repo chưa có source, ưu tiên chốt contracts/schema/toolchain và bootstrap, chưa tự viết tất cả tính năng. Hợp nhất quy tắc hiện hữu, không ghi đè AGENTS hay xóa source.
Áp dụng modular monolith/backend và feature modules/Flutter. Auth/session/AccountPolicy có interface nhỏ, DTO không lộ entity. Không cho feed/profile phụ thuộc chat. Có migration versioned, validation và phân quyền server; AI không chặn request bằng tác vụ dài.
Với task đã được giao rõ, thực hiện, kiểm tra và báo kết quả; không xin xác nhận lặp lại cho thao tác thường lệ. Báo đúng giới hạn nếu thiếu thông tin quyết định. Không tự đánh dấu test chưa chạy là đạt.
Đầu ra: hiện trạng; task thực hiện; file thay đổi; build/test thực tế; vấn đề còn lại; bước tiếp theo.
