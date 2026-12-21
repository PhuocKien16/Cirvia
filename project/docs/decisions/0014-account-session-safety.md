ADR 0014 — Account settings and session safety (Task 15)

Trạng thái: triển khai theo phạm vi Task 15; kế thừa ADR 0002. Không đổi hợp đồng API, schema hoặc vòng đời JWT phía server.

Qua audit, backend đã có JWT ký, bảng user_sessions lưu token_hash/expires_at/revoked_at và POST /auth/logout thu hồi đúng token được gửi. GET /auth/me trả projection riêng tư gồm email, avatar, tên, ngày tạo và trạng thái. PublicUserProfileDto không có email. Không có API refresh hoặc API quản lý thiết bị. Backend hiện trả 401 ở friends/block/saved và 403 ở một số endpoint cũ khi không xác thực.

Settings chỉ đọc AuthController và đi qua các route hiện có của Edit Profile, Blocked Users. Thông tin tài khoản tiếp tục dùng /auth/me; không thêm account repository hoặc endpoint trùng lặp. Phiên đăng nhập chỉ trình bày thiết bị hiện tại và thời điểm kiểm tra thành công, không giả danh sách thiết bị. Version/build lấy từ Flutter build defines được tạo từ pubspec.

ApiException có một định nghĩa tại core/network/api_exception.dart; api_client.dart re-export để giữ tương thích các import hiện có. ApiClient dùng cùng đường xử lý cho GET/POST/PUT/PATCH/DELETE/multipart, chụp revision của phiên trước khi gửi và loại phản hồi sau khi phiên thay đổi. Việc xác minh legacy 403 cũng được kiểm tra revision sau khi hoàn tất.

401 từ request có bearer, hoặc 401/403 trực tiếp từ /auth/me, được đưa về một AuthController để kết thúc phiên. Resource 403 trước hết xác minh /auth/me; các request đồng thời dùng chung lần xác minh. /auth/me 200 giữ nguyên phiên và trả lỗi quyền gốc; probe timeout/offline/5xx không đủ căn cứ để xóa credential. Public login/register/health không gửi bearer và không kích hoạt logout do 401. Không tạo cơ chế refresh token.

Khi khôi phục mà offline, giữ token trong secure storage nhưng chưa mở trang riêng tư cho tới khi /auth/me thành công. Có lỗi kết nối và nút thử lại tại Login. Khi runtime mất phiên, application navigator thay toàn bộ stack bằng Login, xóa snackbar cũ và chỉ điều hướng một lần. App khởi động với đúng một route. Resume xác minh lại tài khoản; lỗi mạng không tự đăng xuất.

Logout được gộp thành một Future. Yêu cầu server chụp bearer hiện tại trước khi AuthController xóa bearer trong bộ nhớ. Sau đó xóa identity, tăng revision, dọn cache và xóa credential cục bộ trước khi chờ server. Logout là request duy nhất được giữ acknowledgement sau khi phiên cục bộ kết thúc. AuthApiRepository không tự đặt/xóa bearer khi response đến muộn; AuthController sở hữu bước đó. Server không xác nhận được thì Login hiển thị rõ chỉ đã đăng xuất trên thiết bị. Không tuyên bố mọi thiết bị bị thu hồi.

SessionManager tuần tự hóa ghi/xóa và ghi token sau metadata để tránh phiên được ghi dở. Chỉ xóa cirvia_secure_auth_token, cirvia_secure_user_id, cirvia_secure_user_role; không deleteAll preferences. Nếu platform không xóa được khóa, ghi đè rỗng để không giữ secret sử dụng được. Nếu cả hai thao tác thất bại, hiển thị lỗi và chặn đăng nhập tài khoản khác cho tới khi thử lại cleanup thành công. SecureSessionStorage không nuốt lỗi I/O. Không lưu token trong SharedPreferences thường hoặc thêm persisted profile/email cache.

Composition root dọn Feed, Profile, Comments, Reports, Search, Blocking, Notifications, Friend Requests, Friends, Saved Posts và Flutter image cache. Controller có sẵn tiếp tục dùng session/generation của chúng; Comments và Reports được bổ sung guard tương tự để completion muộn không ghi lại dữ liệu/lỗi của tài khoản cũ. Public profile/friends controller được tạo theo route tiếp tục nhận session invalidation qua relationship controller dùng chung.

Phạm vi integration cần sửa: auth repository/controller, HTTP exception/client, secure session layer, composition root, application navigator, Login và entry trong Profile. UI mới nằm ở features/settings/presentation. Không sửa model/public DTO, backend production source, OpenAPI, Flyway, dependency/lockfile, Vue, rule hoặc CI.

Kiểm tra gồm unit/widget tests về offline restore/logout, duplicate logout, các HTTP verb, 401 đồng thời, legacy 403/probe offline, phản hồi A đến sau B, cache composition root, route/back/relaunch, dữ liệu account/loading/retry và 360/430dp với text 100/130%. Spring integration tests giữ nguyên 401/403 thực tế, kiểm tra JWT hết hạn, owner từ JWT, email riêng tư và thu hồi đúng phiên trên H2/MySQL riêng. Kết quả runtime và lệnh kiểm tra ghi trong báo cáo Task 15.
