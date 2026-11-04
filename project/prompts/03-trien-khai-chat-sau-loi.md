# Prompt bắt đầu B1 — chỉ dùng sau G-A
Đọc 00, 06, 07, 08, 09 và baseline source. Kiểm tra bằng chứng G-A, không suy ra hoàn thành từ tài liệu. Nếu chưa đạt, liệt kê và sửa task lõi còn thiếu theo phạm vi được giao trước.
Triển khai chat theo B-01 tới B-06, từng task nhỏ. B1 bắt buộc: text 1–1 realtime, một hội thoại/cặp, danh sách/unread, history phân trang, ACK sau commit, gửi lỗi/retry chống trùng, reconnect đồng bộ, read marker, ảnh riêng tư, block/report và membership.
Bắt đầu bằng hợp đồng REST/event, dữ liệu/migration và spike hai client. Ghi rõ sender lấy từ phiên, ACK nghĩa gì, sequence/cursor, timeout/backoff, quyền subscribe và token hết hạn/revoked. Không thay auth hoặc payload posts để tiện chat; không dùng chat SDK thuê ngoài thay toàn bộ nghiệp vụ cần trình bày Client–Server.
Mỗi đợt nâng cấp ghi tác động và chạy hồi quy lõi. Chat lỗi/tắt phải không chặn login/feed/admin. Không tự làm nhóm/video/story. Gọi thoại là B2 riêng sau G-B1. Báo sự thật về test và dữ liệu demo.
