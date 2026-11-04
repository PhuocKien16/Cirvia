# 02 Phân quyền và quy tắc nghiệp vụ
## Ma trận quyền đề xuất
R01–R10 áp dụng A; các dòng chat/call và R11–R13 chỉ áp dụng khi bật B. A không phải cài realtime hoặc tạo bảng chat để đáp ứng tài liệu này.

ADMIN dùng web quản trị; tài khoản admin không tham gia đăng bài cộng đồng trong v1. Đây là quyền nghiệp vụ, không phải quyết định cơ chế token/session.

| Hành động | Chưa đăng nhập | USER hoạt động | USER hạn chế | ADMIN |
|---|---|---|---|---|
| Đăng ký/đăng nhập | Có | Không cần | Được đăng nhập | Được đăng nhập |
| Đọc cộng đồng | Không | Bài công khai | Bài công khai | Qua giao diện quản trị |
| Sửa hồ sơ/avatar | Không | Của mình | Không | Không sửa hộ |
| Đăng/sửa bài và bình luận | Không | Của mình theo trạng thái | Không | Không sửa lời văn |
| Xóa bài/bình luận | Không | Của mình | Của mình | Không xóa thay tác giả; dùng ẩn |
| Thích/bỏ thích | Không | Bài công khai | Không | Không trên web admin |
| Báo cáo | Không | Nội dung người khác còn công khai | Không | Xem/xử lý |
| Báo cáo đã gửi | Không | Của mình | Của mình | Có |
| Xem quyết định/khiếu nại | Không | Của mình | Của mình | Có |
| Gửi khiếu nại | Không | Quyết định của mình | Quyết định của mình | Không gửi hộ |
| Ẩn/khôi phục, hạn chế/gỡ | Không | Không | Không | Có lý do và audit |
| Gửi/nhận chat, bắt đầu/nhận cuộc gọi | Không | Thành viên, không bị block | Không; chỉ đọc lịch sử cũ | Không tham gia bằng tài khoản admin |
| Chặn liên hệ và báo cáo tin đã nhận | Không | Có | Có để bảo vệ bản thân | Chỉ xử lý report, không đọc mọi hội thoại |
| Cấp quyền admin/xóa tài khoản | Không | Không | Không | Không có UI v1 |

## R01 Tài khoản
Email trim và chuẩn hóa chữ thường trước kiểm tra duy nhất. Tên 2–50 ký tự, giới thiệu tối đa 300. Mật khẩu đề xuất 12–128 ký tự; không trim hoặc lưu plain text, chọn password encoder hỗ trợ giới hạn này tại D01. Cơ chế khôi phục mật khẩu ngoài phạm vi; không thiết kế API admin đọc/đặt mật khẩu tùy ý. Admin đầu tiên tạo bằng quy trình bootstrap riêng, không dùng đăng ký công khai.

## R02 Nội dung và ảnh
Bài 1–3.000 ký tự, bình luận 1–1.000 sau trim; thống nhất đếm theo Unicode code point giữa client/server trước triển khai. Một ảnh bài tối đa 5 MiB, avatar 2 MiB; JPEG/PNG/WebP. Kiểm tra bytes ảnh thực tế, không chỉ extension/MIME do client khai. Không tải URL tùy ý từ client bằng backend. Ảnh chưa gắn thành công phải có cơ chế cleanup có giới hạn và không xóa ảnh còn được tham chiếu.
Bản đầu lưu các giá trị giới hạn trong cấu hình chung/backend; validation UI phản ánh cùng quy tắc.

## R03 Vòng đời nội dung
PUBLISHED: công khai cho người đăng nhập; HIDDEN: chỉ tác giả và admin có quyền xem; DELETED: tác giả đã xóa, không còn hiển thị trong danh sách thường. Admin chỉ xem bằng chứng đã lưu trong hồ sơ khi cần.
Sửa nội dung tăng revision. Sửa văn bản tạo AI job mới; sửa ảnh không bắt buộc chạy lại phân tích văn bản. Bài HIDDEN khi sửa vẫn HIDDEN. Nội dung DELETED không được sửa/khôi phục trong v1. Truy cập bình luận phải xét cả trạng thái bài cha. Bộ đếm công khai không tính bình luận bị ẩn/xóa. Tác giả đọc bình luận bị ẩn của mình chỉ trong chi tiết quyết định nếu bài cha không công khai.
Xóa không phá FK/lịch sử; hồ sơ đang mở có thể kết thúc với lý do tác giả đã xóa, vẫn giữ bằng chứng cần thiết. Không tạo quyết định ẩn mới cho nội dung đã xóa; xử lý hành vi tài khoản phải có lý do riêng.

## R04 Phân tích AI
Lưu nội dung trước rồi phân tích nền. Lưu content revision và snapshot/hash đầu vào để truy vết; điểm mô hình không phải xác suất chắc chắn vi phạm quy định Cirvia. Kết quả cũ vẫn giữ để đánh giá nhưng không tự tác động phiên bản mới. AI không tự ẩn/khóa tài khoản trong baseline này.
Job: PENDING → PROCESSING → SUCCEEDED hoặc FAILED. Thử tối đa 3 lần tổng cộng là giá trị ban đầu đề xuất; FAILED có thể requeue thủ công, ghi audit. Worker bị dừng cần cơ chế thu hồi job quá thời hạn xử lý; không để PROCESSING vô hạn. Kết quả phải idempotent theo job và revision.
AI lỗi không đồng nghĩa an toàn; UI admin thể hiện chưa phân tích thành công. Không âm thầm đổi sang mock hoặc từ khóa rồi gọi đó là AI.

## R05 Spam và ưu tiên
Kiểm tra riêng tần suất theo tài khoản và văn bản lặp sau chuẩn hóa. Ngưỡng phải chọn bằng dữ liệu thử, cấu hình và version hóa; không chốt ngưỡng AI tùy tiện. Nhãn/rule/nguồn báo cáo được lưu tách biệt. Không dùng số báo cáo làm bằng chứng tự động kết tội.

## R06 Báo cáo
Lý do SPAM, HARASSMENT, INAPPROPRIATE, OTHER; OTHER bắt buộc mô tả. Mô tả tối đa 1.000 ký tự. Không báo cáo mình; một người chỉ có một báo cáo đang mở cho cùng target (không phụ thuộc revision). Báo cáo lưu revision tại lúc gửi. Nội dung đã ẩn/xóa không nhận báo cáo mới qua client thường.
PENDING → REVIEWING → RESOLVED hoặc REJECTED. RESOLVED: đã xem và xác nhận có vi phạm/đã xử lý; REJECTED: không xác nhận vi phạm hoặc báo cáo không hợp lệ. Cả hai có kết luận. Danh tính người báo cáo không trả cho tác giả.
Một hồ sơ mở trên cặp target+revision; báo cáo và AI cùng revision được gộp. Nếu nội dung sửa, hồ sơ cũ vẫn có snapshot; phiên bản mới có hồ sơ riêng khi cần, liên kết để admin không áp dụng nhầm.

## R07 Hồ sơ và quyết định
Case OPEN → IN_REVIEW → RESOLVED; verdict NO_VIOLATION, VIOLATION hoặc CONTENT_DELETED. Khi có hành động: type WARN/HIDE/RESTORE/SUSPEND/LIFT_SUSPENSION; actor, reason, timestamp, target, revision/evidence và caseId khi liên quan.
Hành động từ trang quản lý trực tiếp cũng phải đi qua service kiểm duyệt tạo record, thông báo và audit. Dùng transaction/version check để chống hai admin ghi đè. Case resolved không sửa lịch sử; phát hiện mới tạo case liên quan.

## R08 Hạn chế tài khoản
Thời hạn đề xuất chọn 1/3/7 ngày, bắt buộc reason và endsAt > startsAt. Không hạn chế tài khoản ADMIN trong v1. User bị hạn chế vẫn đọc, xem báo cáo/quyết định, xóa nội dung mình và khiếu nại. Không sửa hồ sơ, đăng/sửa bài, bình luận, thích, báo cáo nội dung cộng đồng hoặc gửi/nhận tin nhắn mới/cuộc gọi. Ngoại lệ: vẫn chặn liên hệ và báo cáo tin nhắn đã nhận; chỉ được đọc lịch sử chat đã có trước hạn chế.
ACTIVE/SUSPENDED là trạng thái hiệu lực từ các quyết định chưa bị đảo và thời hạn; backend kiểm tra theo thời gian thực, không phụ thuộc hoàn toàn vào cron. Nếu nhiều hạn chế cùng hiệu lực, gỡ một quyết định không gỡ quyết định khác.

## R09 Khiếu nại
Một khiếu nại trên một quyết định xử lý liên quan bản thân (WARN/HIDE/SUSPEND), không có trao đổi nhiều vòng và chưa đặt hạn chót gửi trong v1. Lý do 1–1.000 ký tự. PENDING → ACCEPTED hoặc REJECTED, admin phản hồi bắt buộc.
Chấp nhận đảo tác động quyết định tương ứng, giữ nguyên bằng chứng và lịch sử. Chỉ khôi phục nếu tác giả chưa xóa và không còn quyết định ẩn khác hiệu lực. Ghi kết quả thực tế ngay cả khi không khôi phục được. Không cho khiếu nại quyết định NO_VIOLATION/RESTORE.

## R10 Nhất quán và riêng tư
Thời gian lưu UTC, API ISO 8601 có múi giờ, client hiển thị giờ địa phương. ID và audit actor lấy từ phiên server, không tin userId người dùng truyền để xác định chủ sở hữu. Không lộ chi tiết nội bộ/secret trong lỗi.
Phân trang đề xuất page bắt đầu 0, size mặc định 10 mobile/20 admin, tối đa 50; sort createdAt DESC,id DESC. Thêm bài mới giữa các lần tải có thể dịch offset: client khử trùng ID; nếu cần chuyển cursor phải cập nhật hợp đồng trước.
Ảnh Cloudinary công khai có thể vẫn được truy cập nếu biết URL sau khi bài ẩn. Không tuyên bố việc ẩn bài thu hồi URL ảnh; quyết định D03 phải xác định phương án URL có kiểm soát hoặc giới hạn này trước triển khai ảnh.

## R11 Riêng tư hội thoại
Chỉ hai thành viên USER được đọc hội thoại/tin nhắn/lịch sử gọi; xác thực thành viên cho HTTP, subscription và từng sự kiện realtime. Admin không có endpoint duyệt toàn bộ tin nhắn. Người nhận báo cáo tin nhắn tạo snapshot bằng server, admin chỉ xem tin được báo cáo và metadata cần thiết; không cung cấp toàn bộ lịch sử tự động. Tin nhắn riêng không đưa vào pipeline AI cộng đồng mặc định; v1 xử lý report tin nhắn thủ công.
B1 chưa có sửa/thu hồi/xóa tin để tránh mở rộng trạng thái. Văn bản 1–2.000 Unicode code point; cho tin ảnh một ảnh JPEG/PNG/WebP tối đa 5 MiB, caption tùy chọn tối đa 2.000 ký tự; ít nhất text hoặc ảnh phải tồn tại. Chưa gửi tệp tùy ý/audio message. Một hội thoại trên cặp user đã chuẩn hóa. Chưa có tìm kiếm người lạ toàn hệ thống; bắt đầu liên hệ từ hồ sơ công khai.
## R12 Liên hệ và hạn chế
Nếu một bên block: không tạo tin nhắn/cuộc gọi mới theo cả hai chiều; lịch sử cũ vẫn đọc được. Unblock chỉ do người tạo block; nếu block ngược chiều còn tồn tại thì vẫn bị chặn. SUSPEND ngăn cả gửi/nhận mới và chấm dứt cuộc gọi đang hoạt động; server kiểm tra cả hai phía. Block khi đang gọi cũng kết thúc phiên gọi qua ứng dụng/provider. Phải phân biệt block cá nhân và hạn chế do admin.
Người dùng bị hạn chế vẫn được báo cáo tin đã nhận và chặn liên hệ. Tác giả tin nhắn không xem danh tính người báo cáo hoặc bằng chứng nội bộ khác.
## R13 Tin nhắn và cuộc gọi
Chỉ ACK tin nhắn sau DB commit; unique(senderId,clientMessageId) để retry không trùng. Thứ tự đồng bộ dùng sequence do server cấp theo hội thoại; client dùng read-up-to marker không giảm và không vượt tin đã được phép đọc. Reconnect dùng REST/cursor bù tin, không chỉ dựa socket còn mở.
Gọi v1 chỉ khi hai app đang mở và online; một call hoạt động trên mỗi tài khoản. Metadata gọi do server quản lý, âm thanh không lưu MySQL, không ghi âm. Chưa tuyên bố end-to-end encryption; cơ chế bảo vệ transport/media phải ghi theo implementation đã chọn. State machine và ngoại lệ xem 07.

## R14 Ảnh chat chỉ áp dụng B1
Client preview, server kiểm tra nội dung ảnh và quyền upload/attach; ảnh phải gắn đúng hội thoại và người gửi. Tải ảnh phải kiểm tra membership, không dùng URL công khai của ảnh bài viết làm mặc định cho chat. Giải pháp URL ngắn hạn/proxy/provider chốt D03 bổ sung ở B; URL đã cấp có cửa sổ hiệu lực phải được mô tả rõ. Block không xóa lịch sử hoặc quyền xem ảnh cũ của thành viên theo R12.
Upload xong nhưng chưa gửi thành công: trạng thái media tạm có TTL/cleanup; retry tái sử dụng định danh hợp lệ, không tạo nhiều tin. Preview client không đồng nghĩa server đã lưu. Không có fallback tự công khai ảnh nếu giải pháp private lỗi.
