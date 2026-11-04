# 03 Luồng nghiệp vụ
F01–F10 triển khai A. F11/F13 triển khai B1 sau G-A; F12 triển khai B2 sau G-B1.
Mọi luồng áp dụng ma trận quyền và quy tắc tài liệu 02. Kết quả dưới đây là mong đợi, chưa phải kết quả chạy thực tế.

## F01 Tài khoản và phiên
**Chức năng:** AUTH-01…AUTH-05.

**Điều kiện:** Chưa xác thực hoặc phiên hợp lệ; client app/admin được xác định.

**Các bước:** Client gửi thông tin → server validate → tra tài khoản/băm mật khẩu hoặc kiểm tra mật khẩu → tạo phiên theo D01 → trả dữ liệu tối thiểu → client vào đúng vùng quyền. Đăng xuất thu hồi phiên hiện tại.

**Dữ liệu:** users, sessions theo thiết kế D01.

**Ngoại lệ:** Email trùng; sai thông tin; USER vào admin; hết hạn; credential đã thu hồi. Không tự đăng nhập khi API lỗi.

**Điểm kiểm tra:** Đăng nhập đúng quyền, credential cũ bị từ chối sau logout; không lộ hash.

## F02 Đăng và đọc bài
**Chức năng:** FEED-01, POST-01, POST-04.

**Điều kiện:** USER hoạt động để đăng; người đọc đã đăng nhập.

**Các bước:** Kiểm tra quyền/dữ liệu → upload ảnh qua media service nếu có → transaction lưu bài revision=1 và AI job → commit → trả bài → feed hiển thị → worker phân tích sau. Chi tiết kiểm tra visibility trước khi trả ảnh/bình luận.

**Dữ liệu:** posts, media_assets, moderation_jobs.

**Ngoại lệ:** Upload lỗi giữ bản soạn; upload thành công DB lỗi đưa ảnh orphan vào cleanup. Gửi lại do mất response dùng cơ chế chống trùng đã chốt D07.

**Điểm kiểm tra:** Bài tồn tại và đọc lại được; tạo bài không chờ AI; không có job cho bài chưa commit.

## F03 Sửa và xóa bài
**Chức năng:** POST-02, POST-03.

**Điều kiện:** Chủ bài, chưa DELETED; sửa yêu cầu tài khoản hoạt động.

**Các bước:** Gửi expected revision → kiểm tra quyền/version → sửa tăng revision và tạo job nếu văn bản thay đổi, giữ trạng thái ẩn → hoặc xóa mềm. Xóa làm nội dung không công khai; giữ snapshot kiểm duyệt.

**Dữ liệu:** posts, jobs, media_assets, cases liên quan.

**Ngoại lệ:** Revision không khớp trả conflict, tải lại và không ghi đè âm thầm. Kết quả AI cũ đến muộn giữ ở revision cũ.

**Điểm kiểm tra:** Không sửa bài người khác; xóa không phá lịch sử; không tự khôi phục bài ẩn.

## F04 Bình luận và tương tác
**Chức năng:** COMMENT-01, COMMENT-02, LIKE-01.

**Điều kiện:** Bài cha công khai; USER hoạt động để thêm/sửa/thích.

**Các bước:** Đọc bình luận công khai theo trang; thêm bình luận và job trong transaction; sửa kiểm tra owner/revision; xóa mềm. Thích UPSERT/unique và bỏ thích idempotent.

**Dữ liệu:** comments, post_likes, jobs.

**Ngoại lệ:** Bài cha bị ẩn giữa lúc thao tác phải kiểm tra tại server; conflict concurrent like không tạo bản ghi trùng.

**Điểm kiểm tra:** Bộ đếm phản ánh nội dung được thấy; không gọi API con để vượt quyền bài cha.

## F05 Báo cáo và gộp hồ sơ
**Chức năng:** REPORT-01, REPORT-02, MOD-01.

**Điều kiện:** USER hoạt động, target công khai của người khác.

**Các bước:** Validate lý do và báo cáo đang mở → lưu report với revision/snapshot → tìm hoặc tạo case mở cho target+revision → liên kết nguồn → admin xem → kết luận cập nhật report liên quan.

**Dữ liệu:** reports, cases, case_sources.

**Ngoại lệ:** Báo cáo trùng bị từ chối; target vừa xóa trả không khả dụng; race tạo case phải có ràng buộc/locking phù hợp.

**Điểm kiểm tra:** Không lộ người báo cáo; giữ từng report dù gộp cùng case.

## F06 Quản trị và xử lý nội dung
**Chức năng:** ADMIN-01, CONTENT-01, CONTENT-02, MOD-02, AUDIT-01.

**Điều kiện:** ADMIN; case hoặc nội dung tồn tại.

**Các bước:** Đọc bằng chứng và revision hiện tại → claim/kiểm tra version case → kết luận → nếu có vi phạm tạo action, cập nhật hiệu lực visibility, tạo notice/audit trong transaction → trả kết quả.

**Dữ liệu:** cases, actions, posts/comments, notices, audit.

**Ngoại lệ:** Admin khác đã xử lý: conflict, tải lại. Revision thay đổi: yêu cầu xem bản mới trước hành động áp dụng bản mới. Không khôi phục DELETED.

**Điểm kiểm tra:** Quyết định có lý do/actor/thời gian; lịch sử không bị ghi đè.

## F07 Thông báo và khiếu nại
**Chức năng:** NOTICE-01, APPEAL-01, APPEAL-02, APPEAL-ADMIN-01.

**Điều kiện:** Chủ quyết định; WARN/HIDE/SUSPEND chưa có khiếu nại.

**Các bước:** Mở notice → xem quyết định → gửi lý do → admin đọc quyết định/snapshot/current state → chấp nhận hoặc từ chối → ghi phản hồi, đảo đúng action nếu chấp nhận → tính lại trạng thái hiệu lực → thông báo.

**Dữ liệu:** appeals, actions, notices, audit.

**Ngoại lệ:** Gửi hộ người khác bị từ chối; trùng khiếu nại bị từ chối; tác giả đã xóa thì không khôi phục, ghi rõ kết quả.

**Điểm kiểm tra:** Chấp nhận không làm mất xử lý khác còn hiệu lực; USER hạn chế vẫn gửi được.

## F08 Quản lý và hạn chế tài khoản
**Chức năng:** USER-01, USER-02, AUTH-06.

**Điều kiện:** ADMIN; target là USER.

**Các bước:** Tìm user → xem lịch sử → nhập lý do/endsAt → tạo action SUSPEND và notice/audit → middleware/service kiểm tra mỗi hành động → hết hạn hoặc LIFT tính lại quyền.

**Dữ liệu:** actions, notices, audit, users.

**Ngoại lệ:** Không target ADMIN; thời gian không hợp lệ; phiên cũ vẫn phải chịu hạn chế mới.

**Điểm kiểm tra:** Không chờ đăng nhập lại mới hạn chế; hết hạn quyền phục hồi nếu không còn hạn chế khác.

## F09 Hồ sơ
**Chức năng:** PROFILE-01…PROFILE-05.

**Điều kiện:** Đã đăng nhập; sửa cần USER hoạt động.

**Các bước:** Đọc bản private/public đúng quyền → sửa trường cho phép → avatar mới kiểm tra và upload → cập nhật DB → dọn ảnh cũ không còn dùng sau thành công.

**Dữ liệu:** users, media_assets.

**Ngoại lệ:** Role/email gửi kèm không được cập nhật; lỗi ảnh giữ avatar cũ; upload orphan được theo dõi.

**Điểm kiểm tra:** Public DTO không chứa email hoặc xử phạt; profile không lộ bài bị ẩn của người khác.

## F10 AI và đánh giá
**Chức năng:** AI-01, AI-02, SPAM-01, EVAL-01.

**Điều kiện:** Job gắn target/revision tồn tại; provider đã chọn bằng spike.

**Các bước:** Worker claim job → lấy snapshot → gọi provider có timeout → lưu nhãn/score/model → kiểm tra rule spam → tạo/gộp case nếu cần, nguồn riêng biệt → mark success. Đánh giá bằng tập riêng, lưu kết quả đo.

**Dữ liệu:** jobs, predictions, rule_hits, cases, case_sources.

**Ngoại lệ:** Provider timeout thử có giới hạn; job quá hạn xử lý được thu hồi; target thay revision không áp kết quả cũ lên bản mới; provider offline không fake kết quả.

**Điểm kiểm tra:** Lưu provenance đầy đủ; AI không tự khóa; dữ liệu đánh giá không dùng để tune ngưỡng.

## F11 Chat và chặn liên hệ
Chức năng CHAT-01…CHAT-05 và CHAT-07. USER mở hồ sơ → yêu cầu mở hội thoại với target → server kiểm tra cặp và quyền → trả hội thoại hiện có hoặc tạo duy nhất → client tải lịch sử và đăng ký realtime đã xác thực. Gửi tin có clientMessageId → server kiểm tra thành viên/block/hạn chế/giới hạn → lưu sequence và tin trong transaction → ACK → phát sự kiện. Phát sự kiện lỗi không mất tin; reconnect tải phần thiếu. Người nhận mở hội thoại gửi read marker; server kiểm tra phạm vi.
Chặn liên hệ lưu block, ngăn gửi/nhận mới và kết thúc call đang hoạt động. Lỗi: IDOR, subscribe hội thoại người khác, token hết hạn, retry, sự kiện trùng/đảo thứ tự. Không tin senderId client cung cấp.
## F12 Gọi thoại
Chức năng CALL-01…CALL-04. Trong hội thoại → xin quyền micro → server kiểm tra hai bên/block/busy → tạo call → gửi lời mời cho phiên online → người nhận chấp nhận/từ chối → tạo quyền truy cập media có hạn theo D09 → CONNECTING → IN_PROGRESS khi thiết lập media thành công → kết thúc và lưu metadata. Thời lượng tính phần kết nối được xác nhận, không tính thời gian đổ chuông.
Timeout lời mời → MISSED; caller hủy trước nhận → CANCELED; từ chối → DECLINED; người bận → BUSY; không thiết lập được media/mất kết nối quá hạn → FAILED. Thu hồi quyền hoặc block/hạn chế phải kết thúc phiên, không chỉ đổi label UI. Không báo IN_PROGRESS chỉ vì người nhận nhấn chấp nhận.
## F13 Báo cáo tin nhắn
CHAT-06. Người nhận chọn tin đã được phép đọc → gửi reason/messageId → server xác thực membership và snapshot → tạo report/case nguồn message → admin xem tin đó, reason và metadata tối thiểu → cảnh báo/hạn chế nếu cần → thông báo và khiếu nại theo F07. Không tái sử dụng HIDE/RESTORE bài viết cho tin nhắn; v1 không thu hồi tin khỏi inbox. Không nhận snapshot do client tự dựng làm bằng chứng chuẩn.

### F11 bổ sung nhánh tin ảnh ở B1
Chọn ảnh → preview → upload vào vùng private qua media adapter → kiểm tra owner/conversation → gửi message dùng mediaId và clientMessageId → commit trước ACK → phát event. Xử lý text/ảnh qua cùng message service để giữ thứ tự và idempotency. Upload/gửi lỗi giữ preview và cho retry; orphan cleanup không xóa ảnh đã gắn thành công. Bên nhận tải ảnh sau kiểm tra quyền, lỗi ảnh không làm hỏng lịch sử văn bản.
