# 01 Phạm vi và chức năng Cirvia
## Mục tiêu
Giai đoạn A xây dựng ứng dụng cộng đồng client–server cho một người thực hiện theo lịch lõi 9 tuần, ưu tiên luồng đăng bài → phân tích → kiểm duyệt → thông báo → khiếu nại có truy vết. AI hỗ trợ nhận diện, quản trị viên quyết định cuối cùng.
## Phạm vi giai đoạn A và B
Một cộng đồng chung; hai vai trò USER/ADMIN; Android là nền tảng bàn giao. Bài viết bắt buộc văn bản, tối đa một ảnh. Bình luận văn bản một cấp. Một loại tương tác thích. Người dùng phải đăng nhập để đọc nội dung cộng đồng.
Giai đoạn B1 bắt buộc trong lộ trình tiếp theo: chat văn bản 1–1 và gửi ảnh cơ bản; B2: gọi thoại Internet 1–1. Chỉ triển khai sau khi A đạt G-A. Giai đoạn A chỉ chuẩn bị ranh giới kiến trúc cho B. Chat nhóm, gửi tệp tùy ý/voice message, gọi video, gọi nhóm, nhóm cộng đồng, kết bạn/theo dõi và story thuộc backlog C, chưa có lịch cam kết. Thông báo đẩy, đăng nhập mạng xã hội, quên mật khẩu qua email và kiểm duyệt ảnh bằng AI chưa thuộc A/B. Avatar/ảnh vẫn có kiểm tra upload; nội dung ảnh có thể được admin xem xét thủ công.
## Danh mục chức năng
Các nhóm từ AUTH đến EVAL là giai đoạn A; nhóm CHAT/CALL ở cuối là giai đoạn B. Mọi dòng là chức năng dự kiến, trạng thái ban đầu Chưa làm. Mã màn hình ở tài liệu 04, luồng ở tài liệu 03. Tuần là đích dự kiến hoàn thiện, không khẳng định đã hoàn thành.

## AUTH

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| AUTH-01 | **Đăng ký** (USER). Tên hiển thị, email, mật khẩu và xác nhận; tạo USER mặc định. | Email chuẩn hóa duy nhất; không nhận role từ client; trả lỗi trường hợp lệ. | M01 | F01 | 3 |
| AUTH-02 | **Đăng nhập** (USER/ADMIN). Xác thực tài khoản, cấp phiên cho đúng client. | Sai mật khẩu không tạo phiên; tài khoản USER không vào admin. | M02, A01 | F01 | 3 |
| AUTH-03 | **Duy trì phiên** (USER/ADMIN). Khôi phục trạng thái khi mở lại client nếu phiên còn hợp lệ. | Không tin role do client lưu; phiên hết hạn đưa về đăng nhập. | M02, A01 | F01 | 3 |
| AUTH-04 | **Đăng xuất** (USER/ADMIN). Kết thúc phiên hiện tại. | Dùng lại credential của phiên đã thu hồi không truy cập được API bảo vệ. | M09, A01 | F01 | 3 |
| AUTH-05 | **Phiên hết hạn** (USER/ADMIN). Xử lý thống nhất yêu cầu không còn xác thực. | Không lặp yêu cầu vô hạn; có thông báo và đường đăng nhập lại. | M02, A01 | F01 | 3 |
| AUTH-06 | **Trạng thái hạn chế** (USER). Hiển thị lý do và thời hạn hạn chế. | Vẫn đọc và khiếu nại; hành động bị cấm bị backend từ chối. | M09, M12 | F08 | 7 |

## PROFILE

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| PROFILE-01 | **Hồ sơ của tôi** (USER). Xem tên, giới thiệu, avatar và bài của mình. | Hiển thị bài bị ẩn cho chính tác giả; không lộ cho người khác. | M09 | F09 | 4 |
| PROFILE-02 | **Sửa hồ sơ** (USER). Sửa tên hiển thị và giới thiệu. | Chỉ sửa hồ sơ mình; email và role không thay đổi. | M10 | F09 | 4 |
| PROFILE-03 | **Ảnh đại diện** (USER). Thay avatar qua backend và Cloudinary. | Kiểm tra loại/kích thước; lỗi upload không làm mất avatar hiện tại. | M10 | F09 | 4 |
| PROFILE-04 | **Bài viết của tôi** (USER). Liệt kê bài chưa xóa của mình có phân trang. | Phân biệt công khai/bị ẩn, không trộn bài người khác. | M09 | F09 | 4 |
| PROFILE-05 | **Hồ sơ công khai** (USER). Xem hồ sơ người khác. | Không trả email, trạng thái xử phạt riêng tư hoặc nội dung bị ẩn. | M08 | F09 | 4 |

## FEED

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| FEED-01 | **Bảng tin** (USER). Bài công khai mới nhất, tải thêm và làm mới. | Phân trang có thứ tự ổn định theo createdAt và id; có loading/empty/error. | M03 | F02 | 4 |

## POST

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| POST-01 | **Tạo bài** (USER). Văn bản và tối đa một ảnh, tạo tác vụ phân tích. | Lưu nội dung và tác vụ nguyên tử trong DB; có thể đọc bài sau khi tạo. | M05 | F02 | 4 |
| POST-02 | **Sửa bài** (USER). Sửa văn bản/ảnh của bản thân. | Tăng revision; thay văn bản tạo phân tích mới; bài bị ẩn vẫn ẩn. | M06 | F03 | 4 |
| POST-03 | **Xóa bài** (USER). Xác nhận rồi xóa mềm. | Không còn truy cập công khai; giữ bằng chứng kiểm duyệt có quyền truy cập riêng. | M04, M09 | F03 | 4 |
| POST-04 | **Chi tiết bài** (USER). Xem nội dung, tác giả, thích và bình luận. | Bài không được phép xem không trả nội dung hoặc ảnh cho người không có quyền. | M04 | F02 | 4 |

## COMMENT

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| COMMENT-01 | **Đọc và viết bình luận** (USER). Bình luận một cấp bằng văn bản; đọc có phân trang. | Không bình luận bài ẩn/xóa; tạo tác vụ AI cho bình luận mới. | M04 | F04 | 4 |
| COMMENT-02 | **Sửa và xóa bình luận** (USER). Chỉ quản lý bình luận của mình. | Sửa tăng revision; xóa mềm; nội dung ẩn không tự được khôi phục. | M04 | F04 | 4 |

## LIKE

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| LIKE-01 | **Thích và bỏ thích** (USER). Một kiểu tương tác cho bài công khai. | Unique user/post; thích/bỏ thích lặp không tăng sai bộ đếm. | M03, M04 | F04 | 4 |

## REPORT

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| REPORT-01 | **Gửi báo cáo** (USER). Báo cáo bài hoặc bình luận, chọn lý do. | Không báo cáo mình; không có hai báo cáo đang mở của một người cho cùng nội dung. | M07 | F05 | 5 |
| REPORT-02 | **Theo dõi báo cáo** (USER). Danh sách và chi tiết báo cáo của tôi. | Chỉ chủ báo cáo xem; trả trạng thái và kết luận không lộ nội bộ nhạy cảm. | M11 | F05 | 5 |

## NOTICE

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| NOTICE-01 | **Xem quyết định** (USER). Hộp thông báo xử lý, cảnh báo và hạn chế. | Chỉ người nhận xem; tải lại lấy trạng thái mới; chưa có push. | M12 | F07 | 7 |

## APPEAL

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| APPEAL-01 | **Gửi khiếu nại** (USER). Khiếu nại quyết định liên quan đến mình. | Một khiếu nại/quyết định; tài khoản hạn chế vẫn gửi được. | M13 | F07 | 7 |
| APPEAL-02 | **Theo dõi khiếu nại** (USER). Xem tình trạng và phản hồi. | Chỉ người gửi xem; phân biệt đang chờ/chấp nhận/từ chối. | M14 | F07 | 7 |

## ADMIN

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| ADMIN-01 | **Tổng quan** (ADMIN). Số tài khoản, bài, hồ sơ/báo cáo chờ. | Số liệu từ DB; điều hướng sang danh sách tương ứng, không biểu đồ giả. | A02 | F06 | 5 |

## USER

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| USER-01 | **Quản lý người dùng** (ADMIN). Tìm tên/email, lọc trạng thái, phân trang, xem lịch sử. | USER bị từ chối tại API; không hiển thị hash mật khẩu. | A03, A04 | F08 | 5 |
| USER-02 | **Cảnh báo và hạn chế** (ADMIN). Tạo quyết định có lý do và thời điểm hết hạn; gỡ trước hạn. | Không hạn chế admin trong v1; kiểm tra hiệu lực ở server mỗi hành động. | A04 | F08 | 7 |

## CONTENT

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| CONTENT-01 | **Quản lý nội dung** (ADMIN). Tìm/lọc bài và bình luận, xem chi tiết. | Xem được nội dung ẩn có kiểm soát; không sửa lời văn người dùng. | A05, A06 | F06 | 5 |
| CONTENT-02 | **Ẩn và khôi phục** (ADMIN). Ra quyết định có lý do, lịch sử và thông báo. | Không khôi phục nội dung tác giả đã xóa hoặc còn quyết định ẩn khác có hiệu lực. | A06, A09 | F06 | 5 |

## MOD

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| MOD-01 | **Báo cáo và hàng đợi** (ADMIN). Lọc nguồn, trạng thái, ưu tiên; xem các báo cáo liên quan. | Gộp nguồn cùng nội dung/revision vào hồ sơ đang mở; giữ từng báo cáo. | A07, A08 | F05 | 5 |
| MOD-02 | **Xử lý hồ sơ** (ADMIN). Xem bằng chứng, AI, revision, kết luận và tạo quyết định. | Phát hiện cập nhật cạnh tranh; không áp dụng nhầm revision; mọi quyết định có audit. | A09 | F06 | 7 |

## APPEAL-ADMIN

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| APPEAL-ADMIN-01 | **Giải quyết khiếu nại** (ADMIN). Chấp nhận/từ chối, ghi phản hồi và cập nhật tác động. | Giữ lịch sử cũ; chỉ gỡ tác động của quyết định bị đảo, không xóa các xử lý khác. | A10 | F07 | 7 |

## AUDIT

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| AUDIT-01 | **Xem nhật ký** (ADMIN). Danh sách thao tác admin có phân trang và lọc. | Không có chức năng sửa/xóa audit trên UI; không ghi secret. | A11 | F06 | 5 |

## AI

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| AI-01 | **Phân tích văn bản** (SYSTEM). Phân tích bài/bình luận và lần chỉnh sửa; lưu dự đoán. | Lưu model, nhãn, điểm, revision; kết quả cũ không xử lý bản mới. | A09 | F10 | 6 |
| AI-02 | **Tác vụ và phục hồi lỗi** (SYSTEM). Chạy nền, timeout, số lần thử giới hạn. | Không mất nội dung khi AI lỗi; tác vụ thất bại được nhận diện và xử lý thủ công. | A08, A09 | F10 | 6 |

## SPAM

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| SPAM-01 | **Phát hiện spam** (SYSTEM). Tần suất và lặp văn bản theo tài khoản/cửa sổ thời gian. | Ghi rule/version; phân biệt với điểm AI; không tự khóa tài khoản. | A09 | F10 | 6 |

## EVAL

| Mã | Chức năng và phạm vi | Tiêu chí nghiệm thu | Màn hình | Luồng | Tuần |
|---|---|---|---|---|---|
| EVAL-01 | **Đánh giá AI** (DEVELOPER). Dữ liệu gán nhãn và phép đo Precision/Recall/F1. | Tập đánh giá tách tập chỉnh ngưỡng; báo số mẫu, kết quả thật và lỗi. | — | F10 | 8 |

## Yêu cầu chất lượng
- Kiểm tra quyền và ownership ở backend cho mọi API bảo vệ; client không truy cập MySQL trực tiếp.
- Có trạng thái tải/trống/lỗi và giữ dữ liệu đang soạn khi gửi thất bại nếu còn phiên phù hợp.
- Lưu dữ liệu bền vững qua khởi động lại. Pagination bắt buộc ở danh sách lớn.
- Không có secret trong Git/client/log. Không hiển thị password hash hoặc dữ liệu người báo cáo cho người bị báo cáo.
- Có hướng dẫn cài lại, migration, dữ liệu demo tổng hợp, APK và kiểm thử thực tế.
- Mục tiêu thử nghiệm: đo trên bộ dữ liệu khoảng 20 tài khoản, 200 bài, 500 bình luận; ghi máy và cách đo. Chưa cam kết SLA hoặc quy mô production.
- Tách thời gian phản hồi tạo bài và thời gian phân tích AI; chưa đặt ngưỡng tốc độ khi chưa đo baseline.
## Tiêu chí thành công
Demo xuyên suốt trên app và admin, cùng dữ liệu MySQL; bảo vệ được API; lưu đúng lịch sử; trình bày đánh giá AI thật cùng giới hạn. Không lấy số màn hình hoặc số framework làm thước đo hoàn thành. Giai đoạn B có nghiệm thu riêng cho chat/ảnh và cuộc gọi thật giữa hai client; không coi demo UI hoặc mock signaling là hoàn thành. Chat chưa xong không làm A bị đánh dấu thất bại nếu toàn bộ tiêu chí A đạt, nhưng toàn lộ trình chưa hoàn thành khi B chưa đạt.

## Giai đoạn B1 chat cơ bản và B2 gọi thoại
Chuẩn bị ranh giới từ tuần 1–2; thiết kế chi tiết, thử nghiệm và triển khai sau G-A. CHAT thuộc B1; CALL thuộc B2. Chi tiết: [07 Chat và gọi thoại](07-chat-goi-thoai.md).

| Mã | Chức năng | Tiêu chí nghiệm thu | Màn hình | Luồng |
|---|---|---|---|---|
| CHAT-01 | Tạo/mở hội thoại 1–1 | Một hội thoại duy nhất cho một cặp USER; từ hồ sơ công khai. | M08, M15 | F11 |
| CHAT-02 | Gửi/nhận văn bản | Chỉ thành viên; server lưu trước xác nhận; clientMessageId chống gửi trùng. | M16 | F11 |
| CHAT-03 | Danh sách và lịch sử | Phân trang; reconnect lấy phần thiếu; số chưa đọc tính theo mốc đọc server. | M15, M16 | F11 |
| CHAT-04 | Trạng thái gửi và đã đọc | Phân biệt đang gửi/đã lưu/lỗi; read marker đơn điệu, không suy diễn online=đã đọc. | M16 | F11 |
| CHAT-05 | Chặn liên hệ | Ngăn tin nhắn và cuộc gọi mới từ cả hai phía khi tồn tại block; cho xem lịch sử của mình. | M08, M16 | F11 |
| CHAT-06 | Báo cáo tin nhắn | Người nhận báo cáo một tin được phép xem; admin chỉ xem bằng chứng gửi kèm hồ sơ. | M07, A09 | F13 |
| CHAT-07 | Gửi ảnh trong chat | Một ảnh JPEG/PNG/WebP tối đa 5 MiB mỗi tin; preview, upload lỗi/retry, quyền tải ảnh theo thành viên; không URL công khai mặc định. | M16 | F11 |
| CALL-01 | Bắt đầu gọi thoại | Một cuộc gọi hoạt động trên mỗi tài khoản; kiểm tra quyền, block và phiên. | M16, M17 | F12 |
| CALL-02 | Nhận/từ chối/hủy/kết thúc | Trạng thái server nhất quán; kết thúc idempotent; xử lý bận/không phản hồi. | M17 | F12 |
| CALL-03 | Âm thanh và điều khiển | Quyền micro, tắt/mở micro, chọn loa trong/loa ngoài nếu thiết bị hỗ trợ. | M18 | F12 |
| CALL-04 | Lịch sử và lỗi | Cuộc gọi nhỡ/từ chối/hoàn thành/lỗi và thời lượng kết nối; phân trang chỉ của mình. | M19 | F12 |
