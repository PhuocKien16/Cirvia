# Cirvia kế hoạch thực hiện phiên bản 1.2
Cập nhật 02/11/2026 theo yêu cầu mới nhất của Nguyễn Phước Kiên.

## Quyết định áp dụng
Giữ nguyên trọng tâm ban đầu: app cộng đồng Flutter Android, Spring Boot REST, MySQL, AI hỗ trợ kiểm duyệt và Web Admin Vue 3/Vite/PrimeVue 4. Hoàn thiện và kiểm thử phần lõi trước; sau đó phát triển chat có đủ tính năng cơ bản, tiếp theo gọi thoại 1–1 đã yêu cầu. Chưa viết code ứng dụng trong gói này.
Kế hoạch 9 tuần dành cho giai đoạn A (lõi) theo đề cương; B1 (chat) và B2 (gọi thoại) thực hiện sau cổng nghiệm thu lõi. Không tuyên bố tất cả sẽ xong trong cùng 9 tuần. Nếu hạn nộp phải bao gồm chat, cần điều chỉnh thời gian/khối lượng sau khi đo tiến độ, không âm thầm cắt chức năng hoặc kiểm thử lõi.
Thiết kế khả năng mở rộng ngay ở A nhưng không cài SDK realtime, tạo bảng chat, viết UI chat hay làm thử gọi thoại trong A. Những việc đó chuyển sang B. Chuẩn bị ranh giới module, ID tài khoản, cơ chế phiên, policy, hợp đồng API và kiểm thử hồi quy ngay từ A.

## Thứ tự đọc và làm
1. [09 Việc ưu tiên ngay](09-viec-uu-tien-truoc.md): công việc hiện tại và điều kiện chuyển bước.
2. [01 Phạm vi](01-pham-vi-chuc-nang.md) và [02 Quyền/quy tắc](02-phan-quyen-quy-tac.md).
3. [03 Luồng](03-luong-nghiep-vu.md), [04 Màn hình](04-man-hinh-wireframe.md), [05 Dữ liệu/API](05-kien-truc-du-lieu-api.md).
4. [06 Lộ trình và nghiệm thu](06-backlog-nghiem-thu.md).
5. [08 Kiến trúc để mở rộng](08-kien-truc-mo-rong-va-quy-tac-ai.md): đọc trước khi Antigravity viết code.
6. [07 Chat/gọi thoại giai đoạn sau](07-chat-goi-thoai.md): xác định phạm vi, chưa triển khai lúc này.
Các prompt ở project/prompts dùng theo giai đoạn. Prompt 01 là điểm bắt đầu cho Antigravity; không giao làm toàn hệ thống một lần.

## Phiên bản và ưu tiên tài liệu
Phiên bản 1.2 thay lịch 1.1 ép chat/call vào cuối giai đoạn lõi hoặc bắt thử thoại tuần 2. A giữ nguyên 37 mục chức năng lõi; B1 có CHAT-01…CHAT-07, B2 có CALL-01…CALL-04. Mã cũ giữ ổn định; CHAT-07 bổ sung gửi ảnh cơ bản, là lựa chọn phạm vi cụ thể trong tài liệu này. Nhóm/tệp tùy ý/voice message/video/story nằm backlog C, không tự triển khai.
Các mô tả trạng thái, hạn chế và API là thiết kế dự kiến; không phải kết quả kiểm thử hay mã đã triển khai. Tất cả testcase Chưa chạy. Các quyết định D01–D08 giải quyết theo nhu cầu lõi; D09–D11 chỉ chốt chi tiết khi bắt đầu B.

## Cài tài liệu vào dự án
Gói có project/docs/requirements và project/prompts. Nếu đã dùng bộ tài liệu cũ, so diff rồi thay các file cùng tên bằng bản này; giữ ghi chú riêng của bạn ở file khác trước khi hợp nhất. Không chép README của gói đè README root của dự án. Không có source hoặc AGENTS.md root mới trong gói này.
Nếu khung cũ còn cấm chat hoặc tham chiếu docs/contracts ở root, dùng task chuẩn hóa tài liệu riêng để đồng bộ theo đường dẫn project/...; hợp nhất quy tắc theo prompt 01, không ghi đè AGENTS hiện có. Chỉ thay đổi code khi có task rõ ràng sau đó.
