# 0037 — T29 Flutter Chat trên hợp đồng T27/T28

Ngày: 2026-11-19. Phạm vi do người dùng giao: Flutter integration + presentation, tuần tự T29A–D.

## Kiến trúc và tác động

- Thêm `features/chat/{domain,data,presentation}`: DTO mapping/repository gọi REST T27; transport raw WebSocket T28; controller quản lý phiên, lịch sử, unread, upload và media viewer. Widget không tự gọi HTTP.
- DI dùng cùng `ApiClient`, JWT và vòng đời phiên hiện có. WebSocket lấy credential đang hoạt động trong RAM từ `ApiClient.tokenForAuthenticatedTransport`, không lấy từ kho lưu phiên: khi không chọn “Ghi nhớ”, `SessionManager` không lưu token nhưng REST vẫn đã đăng nhập. Không đổi chính sách ghi nhớ, không lưu token mới. Test đăng nhập `rememberMe=false` → AUTH WebSocket → logout xác nhận điều này. Router thêm Inbox/Conversation; Profile bạn bè ACCEPTED thêm “Nhắn tin”. Không thay chính sách Friends/Blocks hoặc API/schema.
- Điều hướng giữ 5 vị trí, màu/font/logo/token hiện có. Sáu ảnh Cirvia/Stitch người dùng gửi trong hội thoại là tham chiếu. Không có export Stitch riêng để so pixel toàn bộ màn hình; kiểm tra thiết bị cần quyền chạy app.
- `API_BASE_URL` mặc định Android emulator đổi từ cổng 8080 sang cổng Backend thực tế 8888 tại cấu hình chung, vẫn cho phép `--dart-define`.

## REST và realtime

- Tái sử dụng `/api/v1/conversations`, detail, messages, read và attachments theo `project/contracts/chat.openapi.json`.
- `/ws/chat`, subprotocol `cirvia.chat.v1`, AUTH frame rồi SUBSCRIBE; không STOMP/SockJS, JWT trong query hoặc gửi nội dung qua WS. Tham chiếu `project/contracts/chat-realtime.md`.
- Dữ liệu REST là bản ghi chuẩn. Merge theo server ID/sequence; retry cùng clientMessageId, đối chiếu cả sender. Reconnect SUBSCRIBED kích hoạt fetch newest rồi beforeSequence tới mốc đã biết; không giả afterSequence.
- Tổng unread là tổng số **tin** từ tất cả trang REST, không từ trang hiện tại hoặc số hội thoại. Chỉ công bố khi quét đủ và không phát hiện dữ liệu dịch chuyển/lặp; lỗi/giới hạn 1.000 trang trả unknown. WS áp dụng counter tuyệt đối, không cộng từng event. Đối chiếu read cursors không cho snapshot cũ ghi lùi trạng thái.
- Khi WS chưa kết nối: giữ REST, refresh Inbox mỗi 30 giây khi foreground; summary cập nhật tin mới và bù khoảng trống. Không cam kết realtime/background push khi WS Backend chưa sẵn sàng.
- Badge chat tách hoàn toàn `FriendNotificationController`. D4 có “Tất cả” từ nguồn notifications hiện có và “Tin nhắn” theo latest-per-conversation. Mở D4 không ACK chat; chỉ ACK khi Conversation hiện hành, foreground và ở cuối lịch sử.
- Logout/đổi phiên dừng WS/timer, xóa state, pending, ảnh trong RAM và player; bỏ kết quả bất đồng bộ từ phiên cũ.

## Media và Unicode

- T27 đã có binary reserve/PUT/status/private GET, không cần Backend mới. Mỗi file là một message. Hàng đợi Flutter tối đa 10 file/lượt, gửi lần lượt; không tuyên bố một message chứa nhiều attachments.
- Ảnh JPG/PNG/WebP <=5 MiB, Backend kiểm <=20 MP. Video MP4 H.264/AAC <=50 MiB/120 giây/1080p. Flutter kiểm kích thước/magic bytes; Backend quyết định định dạng/codec/dimensions và quyền cuối cùng.
- PUT stream + Content-Length + SHA-256, progress là số bytes được chuyển vào HTTP stream; 100% vẫn chờ Backend kiểm tra và READY. Retry giữ upload/message IDs và checksum. Hủy local abort upload và không POST message; staged media theo TTL T27, không tự xóa DB. Khi POST đang commit không cho hủy vì kết quả có thể đã lưu.
- Không dùng URL công khai. Ảnh private GET vào RAM có giới hạn; video native dùng `networkUrl` với Authorization header trong bộ nhớ và đường dẫn cùng API đã kiểm tra. Không log URL/private text/JWT. Backend không cung cấp thumbnail video riêng; UI dùng play tile và duration thật.
- Emoji dùng Unicode nguyên gốc, không normalize hoặc chuyển sang alias. Picker là dữ liệu bàn phím tĩnh; chèn theo selection và xóa theo grapheme để giữ emoji ZWJ/skin tone/flags.
- Dependency mới: `video_player` 2.14.1 chính thức Flutter và `crypto` 3.0.8 (trước đó đã transitive). `http` minimum ^1.6.0 để dùng abortable streaming, version resolved giữ 1.6.0. Dùng lại `image_picker`; không thêm emoji package. Flutter SDK 3.47.9 có minSdk mặc định 24 phù hợp plugin; không sửa Android config.

## Kiểm thử và giới hạn môi trường

- Unit/widget và analyze dùng bản sao source trên E tại `.guard/t29/test-project`, cache mới trên E. Cache C sẵn có chỉ đọc để dùng lại dependencies; không chuyển cache sang C.
- Trước phê duyệt bổ sung, không chạy Android build và inventory `mobile/build` giữ nguyên. Sau phê duyệt bên dưới, build/cài APK debug được phép; vẫn không chạy clean, không sửa Backend/Web Admin/migrations hoặc xóa thay đổi có sẵn.
- Probe T28 đầu tiên từng trả HTTP 403 trước AUTH. Probe cập nhật đã upgrade đúng subprotocol `cirvia.chat.v1` và từ chối client chưa AUTH với close code 4401. HTTP 403 không còn là blocker hiện tại. Không sửa Backend trong T29; transport loopback chỉ dùng trong test.
- Android đã xác minh emoji Unicode, gửi ảnh/MP4, mở ảnh và phát/tua/tắt âm thanh video từ API riêng tư. APK cuối xác minh AUTH T28 thật với token RAM, reconnect sau background/foreground, D4 không ACK khi mở tab, Chat unread 2→0 khi đọc và bell giữ 1. Profile Shin mở lại lịch sử đúng, video phía nhận phát được. Người dùng chỉ có một emulator nên realtime hai phiên đồng thời còn chưa nghiệm thu. Bằng chứng và các giới hạn khác ghi tại `project/docs/reports/t29-flutter-chat.md`.

## Phê duyệt kiểm thử Android bổ sung

- Sau khi bàn giao 523 test pass, người dùng đã chọn **“Cho phép build/chạy Android để kiểm thử T29”** và đăng nhập emulator, chỉ định bạn bè **shin** để kiểm thử. Phê duyệt này cho phép các output Android trong `mobile/build`; hạn chế Backend/MySQL/Flyway vẫn giữ nguyên.
- Đã phát hiện project có cả Groovy và Kotlin DSL. Cấu hình **hiệu lực** là `android/settings.gradle`: AGP 8.11.1/Kotlin 2.3.10, cùng Gradle Wrapper 8.14.3. File `.kts` song song không được Gradle dùng. Wrapper đã được giữ lại đúng nội dung ban đầu; không nâng AGP/Kotlin hoặc đổi Android config chỉ để xóa cảnh báo.
- Gradle cache mới và temp ở `.guard/t29` trên E; dùng read-only dependency cache C đã có, không chuyển cache sang C. Tái sử dụng debug signing key để có thể cập nhật bằng `adb install -r`, giữ dữ liệu app.
- Lượt build thử Gradle 9.3.1 do đọc nhầm DSL đã được dừng, quay về cấu hình hiệu lực 8.14.3. Kết quả build/cài/chạy cuối cùng ghi trong báo cáo; không coi lượt thử đó là build pass.
