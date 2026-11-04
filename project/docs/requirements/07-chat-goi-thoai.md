# 07 Thiết kế phạm vi chat và gọi thoại 1–1
Phiên bản 1.2: chỉ triển khai B1 sau G-A, B2 sau G-B1. Công nghệ lõi giữ nguyên; transport và provider media còn cần spike D09. Các tên entity/API là đề xuất thiết kế, không phải code đã tồn tại.

## Phạm vi
Chat văn bản và ảnh cơ bản 1–1 (JPEG/PNG/WebP, tối đa 5 MiB/ảnh), lịch sử, chưa đọc/đã đọc, retry, reconnect, block và report một tin nhắn. Gọi thoại Internet 1–1 khi cả hai app đang mở, quyền micro được cấp; gọi/nhận/từ chối/hủy/kết thúc, mute, loa, call history và lỗi. Không video, nhóm, ghi âm, voice message, file, thu hồi/sửa tin, PSTN hoặc incoming call khi app đóng. Không tuyên bố mã hóa đầu cuối khi chưa có thiết kế và chứng minh.

## Ranh giới module dự kiến
backend: communication (conversations/messages/read states/blocks), calls (state/signaling/access media), moderation (xử lý report target MESSAGE), notifications (notice quyết định). Không truy cập repository module khác trực tiếp; qua service để kiểm tra user restriction và audit.
mobile: features/chat và features/calls, mỗi module theo presentation/domain/data; app router thêm route theo task integration riêng; UI task không sửa auth/network. Core realtime là adapter dùng chung; calls có MediaSession interface để tránh UI phụ thuộc trực tiếp provider. Chưa cần tạo web admin chat riêng.
contracts: event schemas bổ sung REST OpenAPI; định nghĩa eventId, sequence/version, member visibility, lỗi, reconnect và timeout. Token/media credential chỉ cấp server sau kiểm tra quyền, có thời hạn. Không lộ secret dài hạn vào mobile.
Đây là kế hoạch mở rộng cây; gói tài liệu không tự di chuyển/sửa source trong Architecture Starter. Bootstrap phải thêm module đúng vị trí khi bắt đầu.

## Trạng thái tin nhắn
Client SENDING → SENT sau ACK DB, hoặc FAILED với retry cùng clientMessageId. READ chỉ khi recipient gửi read marker đã được server kiểm tra. Không gắn DELIVERED nếu chưa triển khai acknowledgment nhận tin riêng. UI có thể thấy sự kiện trước ACK; dùng ID để hợp nhất, không tạo hai bubble.

## Trạng thái cuộc gọi
RINGING → CONNECTING khi accept hợp lệ → IN_PROGRESS khi media đã kết nối → ENDED.
Từ RINGING có thể DECLINED, CANCELED, MISSED, BUSY hoặc FAILED. Từ CONNECTING có thể ENDED khi bên nào kết thúc hoặc FAILED khi timeout. IN_PROGRESS có thể ENDED hoặc FAILED theo lý do. State terminal không quay lại trạng thái active. Reconnect media chỉ trong cửa sổ được cấu hình, không hồi sinh call đã kết thúc.
Caller chỉ hủy lời mời của mình; callee chỉ accept/decline lời mời gửi mình; cả hai end call mình tham gia. Server lấy actor từ phiên và check version. Kế thừa chính sách phiên lõi D01; định tuyến cuộc gọi/thiết bị theo D10 khi làm B2, không tự thay đổi đăng nhập đang chạy.
Lời mời chỉ gửi đến peer có phiên online hợp lệ; presence không bảo đảm mạng/audio sẵn sàng. Offline có thể kết thúc FAILED với reason RECIPIENT_UNAVAILABLE; UI hiển thị rõ. MISSED dành cho lời mời hợp lệ đã chờ mà không được nhận.

## Dữ liệu riêng tư và kiểm duyệt
Không AI quét toàn bộ tin nhắn riêng trong v1, không lưu audio. Report lấy snapshot server của đúng tin nhận được, tối thiểu thông tin bối cảnh; admin chỉ đọc snapshot có trong case. Hành động là cảnh báo/hạn chế tài khoản, chưa xóa tin khỏi lịch sử. Người dùng có thể khiếu nại quyết định tài khoản như quy trình chung.
Đặt giới hạn giữ dữ liệu và backup trong D11; chưa tự tuyên bố xóa vĩnh viễn hoặc bảo mật đầu cuối. Log không chứa body tin nhắn, tokens hoặc audio; chỉ metadata cần debug đã cân nhắc.

## Kiểm chứng trước khi viết UI hoàn chỉnh
Hai client đăng nhập khác nhau; gửi tin qua server, restart/reconnect vẫn có; người thứ ba bị từ chối đọc/subscribe; call audio thật hai chiều, khác mạng khi có thể; mute/end/permission denied/busy/timeouts. Ghi kết quả thực tế và những gì chưa hỗ trợ. Chỉ sau spike chọn implementation, không sinh SDK/provider ngẫu nhiên từ prompt UI.
