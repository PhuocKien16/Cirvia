# T29 — Flutter Chat Full Implementation

Ngày: 2026-11-19. Tổng thể: **PARTIAL — REST, emoji, ảnh/video, AUTH WebSocket, D4 và unread/read cursor đã kiểm tra với Backend thật trên APK cuối; còn nghiệm thu tin đến realtime hai phiên đồng thời và quyền tài khoản C.**

## Kết quả theo giai đoạn

| Giai đoạn | Trạng thái | Bằng chứng / phần còn lại |
|---|---|---|
| T29A | DONE REST trên Android | Profile bạn bè Shin hiện Nhắn tin; nhấn mở đúng lịch sử có sẵn. Kiên gửi lời chào/Unicode bằng picker, phiên Shin tải lại đúng bên nhận. Mở lại hội thoại qua REST không mất/nhân đôi các tin đã kiểm tra. Unit/widget pass. |
| T29B | PARTIAL nghiệm thu hai phiên | APK cuối AUTH thành công với Backend thật, reconnect sau background/foreground giữ nguyên phiên và lịch sử. Chat 2 / bell 1 độc lập; D4 giữ unread 2 tới khi mở đúng hội thoại; đọc xong Chat 0, community 1. Đã xem từ lịch sử thật hiển thị đúng. Còn nhận MESSAGE_CREATED/MESSAGE_READ tức thời hai phiên và bù tin khi mất mạng. |
| T29C | DONE luồng chính trên Android | Emoji ghép/cờ gửi và tải lại đúng; Shin chọn PNG/MP4 từ gallery, gửi qua API thật, nhận Đã gửi và tải lại lịch sử. Ảnh mở toàn màn hình; video H.264/AAC phát hết, tua và bật/tắt âm thanh được. Cancel/retry kiểm thử tự động; chưa thao tác pinch zoom/cancel/retry lỗi mạng trên thiết bị. |
| T29D | PARTIAL | **523/523 toàn bộ suite pass** sau sửa token, **13/13 media/layout pass** sau sửa tương phản viewer. APK debug x64 cuối build/cài/mở pass. Analyze 0 error/warning, 5 info có sẵn, exit 1. Còn E2E realtime hai phiên và tài khoản C không tham gia. |

## Audit T27/T28 và runtime

- Đã đọc controller/DTO/service, `project/contracts/chat.openapi.json`, `project/contracts/chat-realtime.md`, báo cáo và test T27/T28. T27 có TEXT/IMAGE/VIDEO thực, không chỉ schema placeholder. T28 có raw WebSocket JSON; không thiếu hợp đồng để làm client.
- Probe T28 cập nhật tại localhost:8888: **upgrade thành công**, subprotocol `cirvia.chat.v1`; client chưa AUTH bị đóng đúng **4401**. Log `.guard/t29/live-handshake-final.txt`. HTTP 403 của lượt probe ban đầu không còn là blocker; không kết luận thiếu API/CORS và không sửa/dừng Backend.
- GET `/api/v1/conversations` không JWT: **401**. Người dùng đăng nhập trực tiếp trên emulator; đã kiểm tra lần lượt phiên Kiên và Shin, REST nhận/gửi, lịch sử và media thật. Chưa có hai phiên đồng thời để nghiệm thu nhận/đọc realtime.
- Blocker Flutter được chứng minh trong code: DI ban đầu truyền `SessionManager.getToken` cho WS. `rememberMe=false` chủ động không lưu token, nên REST đã đăng nhập nhưng transport nhận null. Đã dùng `ApiClient.tokenForAuthenticatedTransport` lấy token đang hoạt động trong RAM, giữ nguyên lựa chọn Ghi nhớ; không đọc/ghi/log credential để kiểm thử. Test native WS loopback đăng nhập không ghi nhớ, AUTH và logout pass.
- Cấu hình Flutter mặc định vẫn là cổng 8080 trước task; đã đổi duy nhất cấu hình chung thành `http://10.0.2.2:8888/api/v1`. Vẫn hỗ trợ `API_BASE_URL` bằng dart-define cho thiết bị/LAN/production.
- Không bổ sung/sửa Backend, endpoint, MySQL, schema, Flyway hoặc Web Admin. Không chạy migration. Không có migration/API mới cần phê duyệt để sử dụng phần T27/T28 đã có.

### API và events sử dụng thực tế

Base REST: `/api/v1`.

| API / transport | Mục đích |
|---|---|
| POST `/conversations` | Get-or-create với `recipientId`, dùng lại ID hội thoại có sẵn |
| GET `/conversations?page=&size=`; GET `/conversations/{id}` | Inbox, detail, unread từ mọi trang |
| GET `/conversations/{id}/messages?limit=&beforeSequence=` | Lịch sử, phân trang cũ và bù khoảng trống |
| POST `/conversations/{id}/messages` | TEXT/IMAGE/VIDEO, UUID idempotency, một attachment/message |
| PATCH `/conversations/{id}/read` | Read cursor bằng `lastReadMessageId` |
| POST `/conversations/{id}/attachments`; PUT `/conversations/{id}/attachments/{attachmentId}/content` | Reserve và binary upload MIME/Content-Length/SHA-256 |
| GET `/conversations/{id}/attachments/{attachmentId}`; GET/HEAD `/conversations/{id}/attachments/{attachmentId}/content` | READY/metadata, ảnh và video private qua JWT; Backend hỗ trợ Range |
| `/ws/chat`, `cirvia.chat.v1` | AUTH/AUTHENTICATED, SUBSCRIBE/SUBSCRIBED, MESSAGE_CREATED, MESSAGE_READ, CONVERSATION_UPDATED, PING/PONG |

## Hành vi đã triển khai

- Profile người khác: chỉ hiện Nhắn tin khi relationship `friends` đã tải xong, không busy/blocked/restricted. Backend tiếp tục quyết định quyền; start được chống double tap và dùng get-or-create hiện có.
- Inbox: avatar/name đã mask theo DTO, preview theo loại thật, thời gian, unread, tìm trong dữ liệu **đã tải**, phân trang thật, loading/empty/error/retry. Điều hướng dùng vị trí Chat sẵn có; không thêm thanh nav cạnh tranh.
- Conversation: history theo sequence, newest ở cuối, fetch older `beforeSequence`, nhóm ngày, sent/received theo theme hiện có, Unicode giữ nguyên; pending/failed/retry dùng cùng UUID. Đối chiếu server ID và clientMessageId + sender.
- Realtime: JWT chỉ trong AUTH frame, lấy từ phiên REST đang hoạt động trong RAM; subscribe hội thoại được mở, PING, backoff có giới hạn, app background đóng kết nối, foreground/reconnect lấy lại REST. Không đổi lưu phiên/Ghi nhớ. Không gửi nội dung hoặc bytes bằng WS. Chưa có FCM/background OS push.
- Tổng unread quét **mọi trang** T27 trước khi công bố, tuyệt đối không lấy tổng một trang hoặc số hội thoại. Nếu tải thiếu/lỗi/trang dịch chuyển hoặc vượt giới hạn client 1.000 trang, để unknown; không tạo số. Summary cũ không ghi lùi sequence/read cursor; không cộng counter theo frame.
- Đọc: PATCH read khi Conversation hiện hành, foreground và gần cuối lịch sử. Mở Inbox/Notifications không ACK. Counter sau ACK lấy lại từ Backend. Bell vẫn giữ số của FriendNotificationController.
- D4 Tin nhắn dùng latest-per-conversation; tap mở canonical conversation ID. Tất cả giữ nguồn thông báo cộng đồng hiện có và hành động mark-read riêng. API notification hiện cung cấp Friends; không dựng notification likes/moderation chưa có nguồn thật.
- Media: reserve → binary PUT với Content-Length/MIME/SHA-256 → READY → POST message. Một file/một message theo T27; queue tối đa 10 file/lượt, gửi tuần tự. Caption/IDs/checksum giữ khi retry. 100% bytes chưa được coi là thành công trước phản hồi READY. Hủy upload abort và không POST; staged bytes theo TTL Backend, không xóa dữ liệu. Không cho hủy khi POST có thể đang commit.
- Ảnh JPG/PNG/WebP <=5 MiB; video MP4 <=50 MiB/120 giây/1080p H.264/AAC. Client kiểm size/magic bytes, server kiểm thực/codec/dimensions và quyền cuối cùng. Không giả video thumbnail khi DTO chưa cung cấp; hiển thị play tile và duration thật sau phân tích Backend.
- Private image tải qua ApiClient vào RAM có giới hạn; video player dùng URL cùng API đã kiểm tra và Authorization header trong bộ nhớ. Không URL công khai, token query, secret lưu mới hoặc log nội dung/private links. Logout/đổi phiên xóa state/pending/ảnh/player và bỏ response phiên cũ.
- Picker emoji là bàn phím Unicode tĩnh; recent chỉ từ thao tác thật trong phiên picker, không dựng lịch sử. Chèn theo cursor, xóa grapheme đầy đủ. Android đã xác nhận glyph/skin tone/ZWJ và cờ Việt Nam qua thao tác gửi, tải lại bằng REST và đổi phiên.

## Kiểm thử thực tế

- Flutter SDK **3.47.9**, Dart **3.13.7**. Chạy entrypoint `flutter_tools.snapshot` bằng SDK Dart để dùng đúng Flutter CLI. Android build chỉ chạy sau phê duyệt bổ sung.
- Nguồn được sao chép vào `.guard/t29/test-project` trên E; dependencies mới ở `.guard/t29/pub-cache`. Cache C đã có chỉ đọc để tái sử dụng package. Không di chuyển cache sang C.
- `test --no-pub --suppress-analytics --reporter expanded`: **523 pass, 0 fail** sau sửa JWT transport, 3 phút 41 giây. Log `.guard/t29/flutter-suite-final.log`. Sau thay đổi cuối chỉ là màu chữ viewer, media/layout chạy lại **13/13 pass**, log `.guard/t29/media-layout-final.log`. Riêng realtime/auth/session regression **32/32 pass**, log `.guard/t29/realtime-memory-session-tests.log`.
- Gồm test REST/DTO/Unicode, pagination, retry UUID, late session response, friend/nonfriend/pending/blocked/unknown/own Profile, navigation, total unread nhiều trang, partial failures, read ACK, reordered/duplicate events, missed-history resync và native raw WS loopback.
- Media test xác nhận binary stream/headers, reject contentPath lạ trước gửi JWT, 401 session invalidation, byte limit, stable retry sau READY/timeout, cancel trước POST, magic bytes/size, emoji ZWJ. Test layout Inbox/Conversation/composer+queue+picker ở 360/393/412 px. Fixtures chỉ nằm trong `mobile/test`; app runtime chỉ có API repository thật.
- Regression D1–D8/Friends/Blocks/Profile/Feed/Notifications/Settings/auth/session đều pass. Hai test D4 được cập nhật theo yêu cầu thay Chưa đọc thành Tin nhắn; các hành động mark-read và pagination vẫn được kiểm tra.
- `analyze --no-pub --suppress-analytics`: **0 errors, 0 warnings, 5 info có sẵn, exit 1**: 4 deprecated-member info trong `report_modal_bottom_sheet.dart` (withOpacity, groupValue, onChanged) và 1 prefer_const trong `post_controller_test.dart:134`. Không sửa module ngoài T29 để làm xanh báo cáo. Log: `.guard/t29/flutter-analyze-final.log`.
- Trước phê duyệt Android, inventory xác nhận **0 thay đổi mobile/build** (175 file đã tồn tại), **0 thay đổi DB scripts**, **0 thay đổi source Backend/Web Admin** so với đầu T29; hash source mirror đã đối chiếu. Sau đó người dùng đã phê duyệt build/chạy; output build Android từ bước này được phép thay đổi. Không chạy clean, không xóa dữ liệu app.
- Kiểm tra cuối `.guard/t29/final-source-check.json`: **44 file thay đổi**, protectedChanges=[], dbChanges=[], androidConfigChanges=[], mirrorDifferences=[]. Kiểm tra hash không thay thế test hành vi, nhưng xác nhận nguồn đã kiểm thử trùng nguồn bàn giao và các file ngoài phạm vi giữ nguyên so với baseline.

### Android sau phê duyệt bổ sung

- Người dùng đã chọn “Cho phép build/chạy Android để kiểm thử T29”, đăng nhập emulator và chỉ định **shin** làm bạn bè nhận tin thử. Không cần xin lại quyền build/chạy cho lượt kiểm thử này.
- Có emulator `emulator-5554`, app `vn.cirvia.cirvia_mobile` đã cài. UI trước cập nhật xác nhận Profile Shin là bạn bè của tài khoản đang đăng nhập.
- Cấu hình hiệu lực: Groovy `android/settings.gradle` (AGP 8.11.1/Kotlin 2.3.10), Gradle 8.14.3; không dùng bản `.kts` song song. Không nâng các phiên bản này. Lượt thử Wrapper 9.3.1 do đọc nhầm DSL đã dừng và trả Wrapper đúng nội dung ban đầu.
- **Build debug/x64 cuối pass**, CLI exit 0, **82,3 giây**, gồm sửa token realtime và màu chữ trắng của tiêu đề viewer. APK `mobile/build/app/outputs/flutter-apk/app-debug.apk`, **102.149.273 bytes**; log `.guard/t29/android-build-delivery.log`. Lượt build trước sau sửa token cũng pass (240,7 giây). Lượt build native đầu pass sau fallback Kotlin full compile; cảnh báo AGP/Kotlin được giữ nguyên, không nâng dependency/config ngoài phạm vi.
- **Cài cập nhật `adb install -r`: Success**, app mở được trên `emulator-5554`. Hash APK cài trùng artifact cuối, SHA-256 `9f98f23f4d0f52c6fd28882f5675e0e3f15a7cfd7893a30c162344bb82f87a82`; E còn 7,74 GiB. Không uninstall/clear-data. Phiên chỉ trong RAM kết thúc khi APK được cập nhật, nên người dùng đăng nhập lại trực tiếp; không thu mật khẩu hoặc JWT.
- Sau cập nhật cuối, lần mở ngay ban đầu bị màn trắng; khởi động lại riêng tiến trình app đã đến màn hình Đăng nhập. Log chẩn đoán được lọc không thấy fatal/unhandled/isolate/plugin exception; chưa đủ bằng chứng xác định nguyên nhân màn trắng. Không gắn debugger, sửa Android config hoặc clear-data để xử lý. Người dùng sau đó đã đăng nhập Kiên và các kiểm tra trên APK cuối bên dưới đã hoàn tất.
- Đã tạo lại metadata bằng `flutter pub get` với PUB_CACHE E sau khi thấy `.flutter-plugins-dependencies` vẫn trỏ C dù package_config trỏ E. Hiện cả 8 Android plugins đều trỏ E; không đổi version để xử lý lỗi cache. Source Android config giữ nguyên so với đầu task.
- **REST/Unicode thật pass:** Kiên gửi lời chào và chọn emoji ghép/cờ Việt Nam bằng picker; nhận receipt `Đã gửi`, đóng/mở hội thoại tải lại đúng Unicode từ REST. Sau khi người dùng đăng nhập Shin, cùng lịch sử hiển thị bên nhận đúng. Inbox hiển thị latest preview thật; không log nháp/token/nội dung riêng tư khác.
- **Media thật pass trên app độc lập:** PNG kỹ thuật 320×180, 2.580 bytes và MP4 H.264/AAC 160×120, 1 giây, 2.974 bytes được chọn từ Android Photo Picker bởi Shin, upload qua Backend và POST message nhận `Đã gửi`. Video hiển thị duration thật 1 giây sau Backend kiểm tra. Đóng/mở hội thoại bằng REST vẫn thấy đúng cả hai tin. Đây là file kiểm thử được gửi thật qua API; không chèn DB hoặc dựng bản ghi.
- Ảnh tải private và mở toàn màn hình thành công. Native video player tải bằng Authorization header, hiển thị frame, phát tới `0:01 / 0:01`, tua về `0:00` và đổi biểu tượng tắt âm thanh thành công. Retry/cancel khi mạng lỗi có kiểm thử tự động nhưng chưa thao tác trên thiết bị; pinch zoom bằng hai ngón chưa được nghiệm thu.
- Bằng chứng cục bộ trong `.guard/t29`: `t29-image-uploaded.png`, `t29-image-viewer.png`, `t29-video-upload-finished.png`, `t29-video-player-loaded.png`, `t29-video-played.png`, `t29-video-seek-muted.png`, `t29-media-rest-reloaded.png`. Không đưa ảnh/private links vào Git.
- APK cũ chưa có sửa token nên banner chưa kết nối realtime là đúng với lỗi DI được tìm thấy. Trên APK cuối, sau người dùng đăng nhập Kiên, banner biến mất: `realtimeAvailable` chỉ thành true khi client nhận AUTHENTICATED hợp lệ đúng user/protocol. Đây là xác nhận AUTH với Backend thật; chưa coi đó là bằng chứng tin đến/read receipt realtime hai phiên. Không dùng server/socket giả trong app.
- Lượt trước từng gặp ANR `Input dispatching timed out` và bị đóng theo `user request after error`; không có fatal Java stack. Nguyên nhân chưa chứng minh. Sau khi detach debugger và người dùng đăng nhập lại, gallery, upload ảnh/video và native playback đã kiểm thử thành công trên app độc lập. Không quy lỗi plugin chỉ từ ANR; emulator đã có ANR tương tự trước T29.

### Kiểm tra trên APK cuối sau đăng nhập Kiên

- Feed hiển thị **Chat 2, bell 1**, đúng hai tin media Shin đã gửi trong lượt kiểm thử trước. Không cộng hai nguồn.
- D4 mở “Tất cả” rồi “Tin nhắn”: top counter cộng đồng vẫn 1; row Shin có preview video và **unread 2**. Chỉ mở D4/tab không đánh dấu chat đã đọc.
- Tap Shin từ D4 mở đúng hội thoại có ảnh kỹ thuật và video 1 giây bên nhận. Sau đọc ở cuối, quay lại D4 row không còn badge 2; Inbox hiện **0 chưa đọc** và icon Chat không còn badge. Các tin Kiên đã gửi trước hiển thị **Đã xem** từ peerLastReadSequence thật.
- Hội thoại trên APK cuối không còn dòng “Chưa kết nối realtime”; xác nhận client nhận AUTHENTICATED đúng user/protocol trên T28 thật. Nguồn credential trong RAM đã được kiểm tra thực tế, không chỉ loopback.
- Feed sau ACK hiển thị icon Chat không badge và bell vẫn **1**, ảnh `t29-feed-read-counters.png`.
- Profile Shin hiện nút Nhắn tin theo trạng thái Bạn bè thật; nhấn gọi get-or-create và mở đúng lịch sử có sẵn, không chuyển sang hội thoại trống. Ảnh `t29-final-friend-profile.png`, `t29-profile-start-existing-chat.png`.
- Kiên mở MP4 của Shin bằng quyền người nhận và phát tới **0:01 / 0:01** trên APK cuối. Header tên/thời gian đã trắng rõ trên nền tối. Ảnh `t29-receiver-video-ready-final.png`, `t29-receiver-video-played-final.png`.
- Đưa app xuống background bằng Android Home rồi mở lại cùng Activity: giữ nguyên phiên Kiên/hội thoại/lịch sử, không còn banner mất realtime sau AUTH lại. Ảnh `t29-foreground-reconnected.png`. Chưa có tin mới được gửi trong khoảng background nên không coi lượt này là kiểm thử bù tin bị lỡ.
- Bằng chứng D4/AUTH khác: `t29-final-authenticated.png`, `t29-notifications-all-real.png`, `t29-notifications-chat-unread.png`, `t29-final-conversation-live.png`, `t29-notifications-chat-read.png`, `t29-return-route.png`. Các ảnh `t29-feed-after-read.png` và `t29-final-receiver-player-loaded.png` không chụp đúng trạng thái định kiểm tra nên không dùng làm bằng chứng cho tên file đó.
- Người dùng xác nhận **hiện chỉ có một emulator**. Không có phiên Shin đồng thời để kiểm thử push hai phía. Không đăng xuất Kiên hoặc tạo token/phiên giả để vượt giới hạn này; phiên Kiên được giữ lại cuối lượt kiểm tra.

## Phần chưa thể nghiệm thu / bước tiếp theo

1. Kiểm tra nhận MESSAGE_CREATED/MESSAGE_READ tức thời trên **hai phiên đồng thời** Kiên/Shin với APK cuối và bù tin khi mạng gián đoạn. Người dùng xác nhận chỉ có một emulator, chưa có phiên Shin khác. AUTH và reconnect sau background/foreground đã xác nhận; không còn thiếu endpoint/schema hay blocker HTTP 403.
2. **Build/cài/chạy và đăng nhập APK cuối đã hoàn tất.** Trước build cuối E còn 7,74 GiB; không clean, không chuyển cache sang C. Giữ phiên Kiên hiện tại; không cần đăng nhập lại hoặc gửi JWT/mật khẩu qua chat.
3. Sau một tin mới từ phiên Shin khác, xác nhận badge tăng ngay và Kiên nhận trong hội thoại mà không cần poll/reopen. D4 mở đúng hội thoại, mở tab không ACK, unread giảm 2→0 khi đọc và receipt từ lịch sử thật đã kiểm thử trên APK cuối; còn kiểm tra receipt được đẩy tức thời sang phiên kia.
4. Thử gián đoạn mạng/reconnect và retry/cancel upload trên thiết bị; pinch zoom ảnh. Gửi/xem ảnh và upload/phát/tua/mute video thành công đã có bằng chứng, không cần dựng thêm lịch sử để chứng minh.
5. Tài khoản C không tham gia phải bị Backend từ chối đọc hội thoại/media; block/unfriend chặn gửi nhưng giữ quyền đọc lịch sử theo T27. Không tự thay quan hệ thật hoặc tạo token bỏ qua xác thực để nghiệm thu. T29 không sửa chính sách Backend.
6. Chưa có export Stitch đầy đủ để khẳng định pixel-perfect toàn màn hình; giữ theme/logo/font/navigation Cirvia và sáu ảnh được cung cấp, không tự thiết kế lại.

## File thay đổi so với đầu T29

- `mobile/lib/app/app.dart`
- `mobile/lib/app/di/service_locator.dart`
- `mobile/lib/app/router/app_router.dart`
- `mobile/lib/core/config/app_config.dart`
- `mobile/lib/core/network/api_client.dart`
- `mobile/lib/core/network/private_media_source.dart`
- `mobile/lib/features/chat/data/chat_codec.dart`
- `mobile/lib/features/chat/data/chat_realtime_client.dart`
- `mobile/lib/features/chat/data/repositories/chat_api_repository.dart`
- `mobile/lib/features/chat/domain/models/chat_models.dart`
- `mobile/lib/features/chat/domain/repositories/chat_media_repository.dart`
- `mobile/lib/features/chat/domain/repositories/chat_realtime.dart`
- `mobile/lib/features/chat/domain/repositories/chat_repository.dart`
- `mobile/lib/features/chat/presentation/controllers/chat_conversation_controller.dart`
- `mobile/lib/features/chat/presentation/controllers/chat_inbox_controller.dart`
- `mobile/lib/features/chat/presentation/controllers/chat_media_controller.dart`
- `mobile/lib/features/chat/presentation/controllers/chat_media_viewer_controller.dart`
- `mobile/lib/features/chat/presentation/screens/chat_conversation_screen.dart`
- `mobile/lib/features/chat/presentation/screens/chat_inbox_screen.dart`
- `mobile/lib/features/chat/presentation/screens/chat_media_viewer_screen.dart`
- `mobile/lib/features/chat/presentation/widgets/chat_conversation_list.dart`
- `mobile/lib/features/chat/presentation/widgets/chat_emoji_picker.dart`
- `mobile/lib/features/chat/presentation/widgets/chat_media_queue.dart`
- `mobile/lib/features/chat/presentation/widgets/chat_media_tile.dart`
- `mobile/lib/features/chat/presentation/widgets/chat_message_bubble.dart`
- `mobile/lib/features/chat/presentation/widgets/start_chat_button.dart`
- `mobile/lib/features/feed/presentation/screens/feed_screen.dart`
- `mobile/lib/features/notices/presentation/screens/notifications_screen.dart`
- `mobile/lib/features/profile/presentation/screens/profile_screen.dart`
- `mobile/lib/shared/theme/community_theme.dart`
- `mobile/lib/shared/widgets/bottom_nav_bar.dart`
- `mobile/lib/shared/widgets/chat_unread_scope.dart`
- `mobile/pubspec.lock`
- `mobile/pubspec.yaml`
- `mobile/test/chat_entry_notifications_test.dart`
- `mobile/test/chat_layout_test.dart`
- `mobile/test/chat_media_test.dart`
- `mobile/test/chat_realtime_test.dart`
- `mobile/test/chat_rest_test.dart`
- `mobile/test/d4_notification_ui_test.dart`
- `mobile/test/notification_center_test.dart`
- `mobile/test/support/chat_fixture.dart`
- `project/docs/decisions/0037-t29-flutter-chat.md`
- `project/docs/reports/t29-flutter-chat.md` (báo cáo này).

Chi tiết quyết định kiến trúc: `project/docs/decisions/0037-t29-flutter-chat.md`. Dừng tại T29, không triển khai T30/T31.
