# T28 — realtime trên Chat T27 hiện có

19/11/2026. Scope được giao: Spring Boot WebSocket, JWT/session security, after-commit events, summary/read receipts,
tests và contract T29. Không đổi schema, T27 REST DTOs, Flutter/Web Admin hoặc các workflow AI/enforcement.

Audit source: T27 có bốn bảng V14, TEXT/IMAGE/VIDEO, canonical pair, sequence, client UUID, read cursors và media
riêng tư. Không có WebSocket/STOMP infrastructure hoặc messaging dependency trước task. Không tạo hệ thống chat thứ hai.

Chọn Spring WebSocket JSON (`spring-boot-starter-websocket`, version do Boot 3.3.5 quản lý), endpoint `/ws/chat`,
subprotocol `cirvia.chat.v1`. Không STOMP broker/SockJS vì T28 dùng REST để ghi và chỉ cần delivery/control frames;
browser/native đều có thể AUTH trong frame đầu tiên. Không cần endpoint token exchange hay token query.

Nguồn hướng dẫn kỹ thuật: [Spring WebSocket API](https://docs.spring.io/spring-framework/reference/web/websocket/server.html)
và [transaction-bound events](https://docs.spring.io/spring-framework/reference/data-access/transaction/event.html).
API và phiên bản sử dụng thực tế được xác nhận từ POM/JAR 6.1.14 của dự án; không nâng Spring/Boot.

Tách SessionAuthenticator công khai trong Auth để REST filter và WS dùng một chính sách: JWT signature/expiry,
user_sessions đang hoạt động, user ACTIVE/identity khớp. Fetch session+user trong cùng query. Socket chỉ giữ hash và
expiry, không giữ JWT thô. Không gọi repository Auth từ Chat; không đổi cơ chế phát token/login/logout.

ChatService publish internal ChatChange chỉ có IDs/sequence khi tạo mới/gửi mới/read cursor tăng, trong transaction
hiện có. Listener AFTER_COMMIT enqueue bounded worker; không fallback outside transaction. Exact replay/stale ACK
không publish. Query DTO riêng cho recipient ở REQUIRES_NEW để không đọc persistence context đã commit.
Event/WS failure được cô lập, không làm REST write đã commit thành lỗi. Không tạo outbox khi chưa có yêu cầu delivery bền vững.

Subscription theo conversation kiểm T27 read policy trên mỗi command; delivery kiểm lại JWT/session/account và
membership bằng snapshot T27. ADMIN ngoài cặp không có bypass. Block vẫn đọc lịch sử/subscribe, gửi REST bị chặn
theo quyết định T27; không tự diễn giải T28 thành thay đổi quyền lịch sử. Summary tự động chỉ gửi cho principal của
hai participant; không cho chọn queue/userId. Media event chỉ DTO, không private storage key hoặc bytes.

Auth timeout/expiry/revoke sweep, per-user/global connection caps, rate/frame/subscription bounds, serialized sends
và bounded fanout tránh registry/buffer tăng vô hạn. Logs lifecycle chỉ identifier/code, không body/JWT/errors thô.
Ephemeral process-local delivery không cam kết offline/at-least-once; REST là đường resync/reconciliation bắt buộc.

Contract và thuật toán client: [chat-realtime.md](../../contracts/chat-realtime.md).
Báo cáo kết quả: [t28-realtime-chat.md](../reports/t28-realtime-chat.md).
Không có Flyway migration, incompatible REST change hoặc architecture gate cần duyệt thêm cho scope này.

Tests dùng loopback server cổng ngẫu nhiên, JWT/HTTP/WS thật, test profile và DB cô lập; không credentials production,
không gọi OpenAI. Dependency/cache bổ sung tại backend/target/t28/m2 trên E, đọc cache cũ trên C như nguồn file;
không đổi Maven settings toàn máy hoặc di chuyển cache sang C.
