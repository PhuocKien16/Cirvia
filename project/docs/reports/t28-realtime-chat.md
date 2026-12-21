# T28 — Realtime Chat Backend

19/11/2026, Asia/Bangkok. **PARTIAL khi xét runtime developer đang chạy trên 8888; code/tests/JAR T28 đã hoàn tất.**
Persisted T27 messages được phát qua WebSocket thật cho participant trong test servers H2/MariaDB; summary/read
receipts đúng DB và các test pass. Kiểm tra cuối vào tiến trình đang có trên 8888 trả HTTP 403 cho handshake;
chưa xác nhận runtime đó nạp T28. Cần Reload Maven/restart cấu hình cirvia rồi nghiệm thu tại cổng developer.
Dừng trước T29/T30; không tự dừng tiến trình IDE đang chạy của user.

## Audit và lựa chọn

- T27 thực tế có TEXT/emoji/IMAGE/VIDEO, private upload/download, clientMessageId, canonical pair, message sequence,
  read cursor và bốn bảng Flyway V14. Không viết lại Chat/Media, không tạo persistence path thứ hai.
- Trước T28 không có WebSocket/STOMP infrastructure hoặc dependency. Thêm starter WebSocket do Boot 3.3.5 quản lý:
  Spring WebSocket/Messaging 6.1.14, Tomcat WebSocket 10.1.31; không nâng Boot/Spring/dependency cũ.
- Chọn WebSocket JSON raw, không STOMP/SockJS/broker. Ghi message/read vẫn qua REST T27; socket phục vụ AUTH,
  subscribe và nhận events. Không cần schema hoặc API REST không tương thích; **không có phần chờ phê duyệt**.
- DB thật audit chỉ đọc: MariaDB 10.11.16, Flyway V1–V14 success, V14 checksum `-1275344649`. Bốn bảng Chat ở
  `cirvia` vẫn rỗng; không tạo fixture/data giả ở DB thật. Native tests dùng schema cô lập T27 đã có, ddl-auto validate.

## Endpoint, event và quyền

Contract đầy đủ cho T29: [chat-realtime.md](../../contracts/chat-realtime.md).
Quyết định kiến trúc: [ADR 0036](../decisions/0036-t28-realtime-chat.md).

| Phần | Hành vi thực tế |
|---|---|
| Endpoint | `ws://localhost:8888/ws/chat`, cùng port Backend cấu hình sẵn; tests dùng 127.0.0.1/cổng ngẫu nhiên |
| Subprotocol | `cirvia.chat.v1`, bắt buộc; không STOMP destination/SockJS |
| AUTH | First JSON frame chứa Bearer JWT, trong 5s sau Upgrade; AUTHENTICATED mới có quyền subscribe |
| SUBSCRIBE/UNSUBSCRIBE | `{type,conversationId,requestId?}`, kiểm membership T27/ACTIVE; ACK chỉ về chính socket |
| PING | App-level JSON PING khoảng mỗi 25s, nhận PONG/serverTime; idle 60s đóng kết nối |
| MESSAGE_CREATED | Chỉ subscription đúng conversation; MessageDto T27 thật, IDs/sequence/senderId/clientMessageId và createdAt |
| CONVERSATION_UPDATED | Chỉ các socket của hai principal sở hữu conversation, kể cả chưa subscribe; ConversationDto riêng cho recipient |
| MESSAGE_READ | Chỉ sau cursor thật đã tăng và commit; readerId/messageId/sequence/lastReadAt |
| Ghi dữ liệu | POST message/PATCH read bằng REST T27; SEND/READ/server event frames từ client không ghi dữ liệu |

Message `createdAt` là sent-at timestamp theo DTO T27; không đổi tên field cũ. Envelope thêm eventId/type/
conversationId/sequence/occurredAt/data. Event IDs ổn định, có thể dùng để deduplicate; chưa có global delivery offset.
TEXT giữ nguyên Unicode, emoji family/ZWJ/skin tone/flag/NFD. IMAGE/VIDEO chỉ AttachmentDto đã persist và ATTACHED;
contentPath vẫn cần JWT, không đưa bytes/base64/token/storage key/physical path vào event.

SessionAuthenticator công khai được dùng chung REST và WS: signature/expiry JWT, phiên còn hiệu lực/chưa revoke,
subject khớp user trong session và user ACTIVE. Không log/persist JWT thô; socket chỉ giữ hash phiên, userId, expiry.
Mỗi command và delivery kiểm lại session; expiry sweep 1s, silent revoke/account check chu kỳ 5s. Auth lỗi đóng 4401.

USER C/ADMIN ngoài cặp không subscribe/đọc/gửi/infer payload chat A–B; cùng code lỗi cho ID không tồn tại và không
được phép. Không cho client chọn user queue/viewer/sender. Origin theo danh sách hiện có, không wildcard; query string
bị từ chối. Native không có Origin vẫn cần JWT AUTH. REST security ngoài Upgrade GET `/ws/chat` được giữ nguyên.

Quy tắc block **giữ đúng T27 đã được user chốt**: participant ACTIVE vẫn đọc/subscribe lịch sử sau block/unfriend;
REST gửi mới trả 403, profile bị hạn chế được mask. Không tự chuyển sang cấm đọc lịch sử. T28 không thêm workflow
push block/account-status; T29 refresh REST khi 403/401 hoặc cần xác minh lại canSend/profile.

## Transaction, ordering và reconnect

- ChatService publish internal IDs-only ChatChange trong transaction đã có. Listener AFTER_COMMIT mới enqueue;
  rollback/failed save không có event thành công. Replay message và stale/duplicate read ACK không publish lại.
- Fanout worker lấy DTO bằng REQUIRES_NEW, không dùng persistence context đã commit. Counters lấy query thật của
  T27, không tăng theo số frame. Event/WS failures được cô lập, không thay kết quả REST write đã commit.
- Serialized sends, 2 workers/queue 256, buffer 64KiB; caps 128 sockets/process, 8 pending AUTH/IP, 4/user,
  100 subscriptions/socket và 20 commands/giây. Không retry vô hạn hoặc lưu thêm history trong memory.
- Live delivery **best effort, process-local**; không durable outbox/offline queue/at-least-once/exactly-once guarantee.
  Có thể duplicate/reorder khi merge hoặc mất event khi disconnect/restart/backpressure. Đây không phải broker cluster.
- T29 AUTH → SUBSCRIBE/ACK → REST resync, buffer frames trong lúc fetch; đi history newest/beforeSequence tới vị trí
  đã biết; dedup messageId/clientMessageId+sender, sort sequence, merge read cursor monotonic và counters từ snapshot.
  Không tự giả afterSequence API. Contract mô tả chi tiết reconnect/backoff và RESYNC_REQUIRED.
- Production dùng WSS và proxy Upgrade/Connection, timeout phù hợp PING. Nhiều Backend instances cần distributed
  delivery/broker riêng; không tự thêm Redis/outbox/migration trong T28.

## Kết quả kiểm thử thực tế

| Kiểm tra | Kết quả |
|---|---|
| Backend compile | PASS |
| H2 + HTTP/WebSocket thật + T27/Auth/T25–T26 policy regression | **78/78 pass**, 0 failure/error/skip |
| WebSocket integration trên MariaDB cô lập, HTTP/WS thật | **9/9 pass**, 0 failure/error/skip |
| Backend package `-DskipTests` | PASS; test đã chạy riêng, không chạy lại ở bước package |
| JAR | Có handler/WebSocket dependencies/V14; không .env/private media/backup/native exe |
| Phạm vi | Migration cũ, Flutter/Web Admin và 175 file mobile/build giữ nguyên |

Lượt H2 cuối gồm AccountSessionSafetyIntegrationTest (3), ChatContractTest (1), ChatRestIntegrationTest (19),
ChatMediaInspectorTest (5), ChatWebSocketIntegrationTest (9), UtcMicrosecondTimestampTypeTest (1),
AppealPolicyTest (12), EnforcementPolicyTest (20), ModerationPolicyTest (8).

Chín WS integration cases dùng actual loopback server + Java HTTP/WebSocket client, không mocked transport/repository:

1. A/B AUTH/subscribe; A REST send persist một lần; B nhận Unicode đúng, A/B summary unread thật; B read → A receipt;
   B gửi emoji ngược lại. C không nhận message/summary của cặp.
2. Exact retry/conflict/outer transaction rollback không thêm tin hoặc phantom event; reconnect AUTH/subscribe và REST
   history lấy đủ tin offline, không nhân đôi dữ liệu persist.
3. Missing/invalid/expired JWT bị từ chối; logout/revocation đóng socket và REST token đó cũng không dùng được.
4. Block vẫn đọc theo T27, REST gửi mới bị chặn; ADMIN ngoài cặp không subscribe hoặc dùng SEND để ghi.
5. Query token, origin không cho phép và thiếu subprotocol bị chặn handshake.
6. JWT hết hạn sau AUTH và binary frames làm đóng kết nối đúng policy.
7. PNG và MP4 H.264/AAC thật đi qua reserve/PUT/send T27; WS chỉ có metadata an toàn; peer GET staged 404,
   GET file đã gửi có JWT trả đúng bytes. Không tuyên bố Flutter player/UI đã triển khai.
8. Actor SUSPENDED và kết nối không hoàn tất AUTH bị ngắt.
9. Duplicate read ACK giữ nguyên timestamp/counter, không phát receipt/summary lần hai.

Tests không cần account/JWT production, không gọi OpenAI. Dynamic test properties buộc AI false/key rỗng, DB mặc định
H2 riêng; native URL chỉ chấp nhận local schema prefix `cirvia_t27_validation_`, validate, không create/drop/migrate.
Không chạy Flutter/Android build/clean/analyze hoặc Web Admin build.

Cache/dependencies bổ sung nằm E tại `backend/target/t28/m2` (khoảng 78MiB trước package); cache C chỉ đọc làm file
repository. Không sửa settings toàn máy. Logs/reports local Git-ignored ở `backend/target/t28/`: compile.log,
ws-h2.log, ws-mariadb.log, h2-regression.log, h2-reports/, mariadb-reports/, h2-summary.json, mariadb-summary.json,
live-database-audit.json, package.log, package-manifest.json và scope-check.json.

JAR: `backend/target/cirvia-backend-0.0.1-SNAPSHOT.jar`, 61.924.002 bytes, SHA-256
`67FFF54F712C98F20386432157866D87423B5D6E379AB110EE99B4069A2C6F2E`.

## File thay đổi

- `backend/pom.xml`: thêm starter WebSocket tương thích, không nâng phiên bản cũ.
- `auth/service/SessionAuthenticator.java` mới; `auth/repository/UserSessionRepository.java` thêm fetch session+user;
  `common/security/JwtAuthenticationFilter.java` dùng public authenticator chung và sanitized failure logging.
- `chat/event/ChatChange.java` mới; `chat/service/ChatService.java` thêm publication sau mutation thật và read DTO helper;
  `chat/repository/ChatMessageRepository.java` thêm read-only lookup, không đổi SQL schema/REST DTOs.
- `chat/realtime/ChatSocketHandler.java`, ChatRealtimePublisher.java, ChatRealtimeQuery.java, ChatWebSocketConfiguration.java mới.
- `common/config/SecurityConfig.java`: chỉ permit Upgrade endpoint; `application.yml`: logging WS INFO, không log payload.
- `src/test/java/vn/cirvia/chat/realtime/ChatWebSocketIntegrationTest.java` mới.
- `chat/README.md`, `project/contracts/README.md`, `project/contracts/chat-realtime.md`, ADR 0036 và báo cáo này.

`project/prompts/webadmin/T29-Cirvia-Flutter-Chat-FULL-Codex-FINAL.md` xuất hiện trong lúc task chạy là file của user,
được giữ nguyên và chưa đọc/triển khai như một task mới. Snapshot có 20 path thay đổi, gồm 19 file T28 và file user này.

Không sửa schema/Flyway, frontend, auth token issuance/session storage design, task prompts hoặc thay đổi chưa commit ngoài scope.

## Chạy và thử hai người dùng

1. Reload Maven để nhận starter WebSocket, khởi động cấu hình **cirvia** của Backend (8888 như trước). JAR đã đóng gói
   có đầy đủ dependency. Task không khởi động Backend trên 8888; test servers dùng port ngẫu nhiên và đã dừng.
   Cuối task có tiến trình khác đang giữ 8888 (PID 7876); probe subprotocol đúng, không query/Origin/token, nhận HTTP 403.
   Không kết luận chắc nguyên nhân từ một status: cần xác nhận runtime/classpath/config sau restart bằng code mới.
2. Dùng hai tài khoản ACTIVE/ACCEPTED A/B, lấy JWT bằng login REST hiện có; giữ token trong bộ nhớ công cụ, không URL/log.
3. Mở hai WS clients tới `/ws/chat`, chọn subprotocol `cirvia.chat.v1`, gửi AUTH riêng và chờ AUTHENTICATED.
4. Tạo/lấy conversation qua REST T27, gửi SUBSCRIBE conversationId ở cả hai; đợi SUBSCRIBED.
5. A POST TEXT/emoji bằng clientMessageId UUID mới. B nhận MESSAGE_CREATED và CONVERSATION_UPDATED; A cũng có summary.
   B PATCH read bằng messageId, A nhận MESSAGE_READ, unread của B về đúng giá trị. Retry UUID/read ACK không tạo dữ liệu/event mới.
6. Reserve/upload/send ảnh hoặc MP4 theo API T27; kiểm WS event chỉ metadata, GET bytes bằng JWT. Không upload file qua WS.
7. Ngắt B, gửi thêm tin qua REST, kết nối lại/AUTH/subscribe rồi resync REST theo contract. Không coi WS là offline queue.
8. Thử C subscribe cùng ID → CONVERSATION_UNAVAILABLE; logout token → AUTH_REVOKED/4401; thử block → REST gửi 403 nhưng
   lịch sử vẫn đọc được đúng T27. Không cần Flutter hoặc Chat UI để kiểm thử Backend.

Lệnh đã dùng (Maven path lấy từ IDE, Java 17; TMP/TEMP/java.io.tmpdir đặt trên E):

```powershell
& $cirviaMaven -o -B -ntp -s backend/target/t28/maven-settings.xml -f backend/pom.xml `
  '-Dtest=ChatWebSocketIntegrationTest,ChatRestIntegrationTest,ChatContractTest,ChatMediaInspectorTest,UtcMicrosecondTimestampTypeTest,AccountSessionSafetyIntegrationTest,ModerationPolicyTest,EnforcementPolicyTest,AppealPolicyTest' test
```

Native run chỉ chọn ChatWebSocketIntegrationTest, set T28_MYSQL_URL/USER/PASSWORD trong process cho schema test đã có;
T27_FFPROBE_PATH/T27_FFMPEG_PATH/T27_VIDEO_FIXTURE trỏ executable/fixture thật trên E. Không truyền credentials qua CLI.
Nếu không có native fixture, media test không được tính là verified video; cả hai lượt nghiệm thu ở đây có fixture và 0 skip.

## Giới hạn và bước sau

Không thiếu schema/API trong source hoặc có migration chờ duyệt. **Blocker nghiệm thu runtime developer:** handshake
ở 8888 hiện 403; kiểm tra AUTH/subscription tại port này chưa pass. Code và actual test-server transport đã verified;
không báo runtime developer hoạt động trước khi user reload/restart rồi kiểm thử lại. Probe chỉ mở handshake/command
không xác thực, không dùng credentials thật hoặc tạo dữ liệu; bằng chứng `backend/target/t28/live-handshake.txt`.
Chưa benchmark tải hoặc triển khai cluster/offline
delivery bền vững. Frontend/player, emoji picker, WS client integration T29, post sharing/reactions T30/T31 chưa triển khai.
Runtime network ở cấu hình developer 8888 chỉ được nạp khi user khởi động lại Backend; test kết quả là server test thật
với DB cô lập, không thao tác tài khoản/nội dung production. Dừng tại T28.
