# T31.7 — Stories 24h và reply riêng tư qua Chat

Ngày 20/11/2026, Asia/Bangkok. Owner xác nhận riêng **“duyệt 0043-A Backend và 0043-B V17”**. Triển khai sau T31.6 Chat/Voice, theo [ADR 0043](../decisions/0043-t31_7-stories-private-chat-replies-proposal.md) và [prompt T31.7](../../prompts/webadmin/Cirvia_T31_7_Stories_24h_Instagram_Style_Codex.md). Không chuyển T32.

| Giai đoạn | Kết quả |
|---|---|
| S1 audit/đề xuất | DONE; đã kiểm Entity/Repository/Service/Controller, schema, media, Friends/Block và Chat trước code; [checkpoint S1](t31_7-stories-s1.md) giữ lịch sử |
| S2 Backend/V17 | DONE; API và dữ liệu thật; V17 kiểm DB riêng, backup/restore/validate/preservation rồi apply DB chính |
| S3 Flutter | DONE mã nguồn/autotest; Feed rail, tạo/preview/crop, Viewer/seen/delete và Story reply/card nối API thật |
| S4 automated QA | PASS; 56 Backend, kiểm bổ sung13 lượt về contract/pagination, 160 Flutter và1 live Flutter→REST/WebSocket/MariaDB |
| S4 Android/device QA | CHƯA CHẠY; không build/run/clean, Gradle/emulator/Kotlin compilation hoặc cài APK theo giới hạn người dùng |

## Kết quả và quyền riêng tư

Story một ảnh JPEG/PNG/WebP ≤5 MiB/20MP hoặc MP4 H.264 + optional AAC ≤15 giây/10 MiB/1080p. Backend kiểm bytes/container/streams và decoded duration thật; không tin filename/duration client. Luồng reserve UUID → binary/SHA-256 → lease/version → READY → publish claim dùng private storage/inspector hiện có qua facade, không public URL/BLOB. Tối đa5 active Story, 10 init trong rolling24h gồm failed/deleted, staging1h, lease5 phút.

Server đặt createdAt và expiresAt=+24h. Owner hoặc bạn bè ACCEPTED, cả hai ACTIVE và không block hai chiều; admin không bypass. Feed/detail/seen/media/reply/preview kiểm quyền hiện tại. Expiry loại dữ liệu ngay dù cleanup chưa chạy; stream dừng đọc ở deadline. GET/HEAD/Range có JWT, no-store/private/nosniff, không token query/original filename/storage key trong DTO. Seen thật, idempotent; own view không tăng count, count chỉ owner, không viewer list giả hoặc notification mỗi view/publish.

Reply gọi POST /stories/{id}/replies, atomic get/create canonical conversation và lưu STORY_REPLY (text + storyId). Tái sử dụng khóa User → conversation → Story, sequence, UUID retry, AFTER_COMMIT MESSAGE_CREATED/CONVERSATION_UPDATED, unread/read và thông báo Chat. Rollback không để empty conversation hoặc event thành công. Exact replay không tăng message/unread/event. Không self-reply; author lấy từ Story. Notification preview “Đã trả lời tin của bạn”.

Không snapshot caption/thumbnail/media URL vào message/WS. Chat batch preview kiểm membership và Story quyền/expiry mới; unavailable chỉ còn reference IDs/available=false/story=null. Text Chat giữ nguyên sau hết hạn/xóa/purge. Cleanup batches100 mỗi60s, media target xóa trong24h sau expiry/deletion; lỗi giữ key để retry. Tombstone30 ngày; public ChatStoryReferenceService giải phóng story_id trước purge, FK RESTRICT không cascade xóa lịch sử Chat. Không hứa file đã xóa khi storage thất bại.

## Flutter và giao diện

Thay rail suy từ post authors bằng nhóm Story/seen thật, own avatar có dấu+, phân trang và loading/retry. Create dùng gallery ảnh/video và camera ảnh hiện có; preview, caption, thao tác **Cắt ảnh4:5 tạo PNG thật**, progress theo bytes, giữ caption/UUID khi retry, hủy không báo gửi thành công. Lỗi quyền picker có hướng dẫn rõ. Không thêm package/lockfile/native Android config.

Viewer theo ảnh tham chiếu: avatar/tên/age/close, media bo góc, segmented progress, tap trái/phải, giữ pause, vuốt/back; footer “Trả lời tin...” ở cuối, emoji trong input và Send ở phải. Owner có seen count/xóa kèm xác nhận. Cirvia Light/Dark/#2563EB và component chung được giữ. Reply giữ caret/Unicode/draft, khóa double-send; UUID giữ qua retry/revalidation.

Controller dùng serverNow/expiresAt và stopwatch đơn điệu, trừ thời gian request để không kéo dài quyền. Pause/keyboard không gia hạn expiry. Đổi phiên/background/rời route loại media, evict MemoryImage/dispose player, bỏ response cũ; resume authorize trước hiển thị. Kiểm quyền định kỳ không dựng lại input/làm mất focus. Own menu/dialog pause progress và vẫn giữ deadline. Controllers được tạo một lần mỗi route.

StoryReplyCard dùng text reference/media type/caption được authorize + text reply, không cache thumbnail. Bấm card kiểm quyền lại trước mở Viewer. Unavailable che metadata Story, giữ text riêng tư trong Chat. Screen/widget không HTTP; controller/repository được inject; runtime không mock/fake conversation hoặc message event.

## API/schema đã triển khai

Active: [stories.openapi.json](../../contracts/stories.openapi.json) v1.0.0, [chat.openapi.json](../../contracts/chat.openapi.json) v1.3.0 và root OpenAPI refs. Có9 paths Stories: upload reserve/content/outcome, publish, grouped feed, detail/delete, seen, media GET/HEAD/Range, reply. Chat thêm GET /conversations/{id}/story-replies theo batch≤50; DTO Message thêm nullable storyId và type STORY_REPLY. Generic Chat send/upload giữ type cũ, không cho gửi Story bằng endpoint không kiểm quyền. Wire preview `{messageId,storyId,available,story}`. [Draft](../../contracts/proposed/t31_7-stories.md) được đánh dấu lịch sử đã duyệt.

V17 vendor MariaDB/MySQL: story_uploads, stories, story_views; nullable chat_messages.story_id + FK/index và message-shape CHECK. Unique claim/owner linkage,24h expiry, caption/media bounds và distinct seen được ràng buộc. Không sửa V1–V16 hoặc bảng Post/Like/Reaction/Friend/Notification. Endpoint401 mới chỉ mở rộng entry point cho URL Stories; auth/session/guards cũ không đổi.

## Backup và apply V17

- Backup cuối: `.local-backups/t31_7/cirvia-before-v17-20261120-204016.sql`, **98.734 bytes**.
- SHA-256: `4F992666AE998A5062ECF26FE0E1F900B1294B6EE1069542608428FCED8D0E83`.
- Đã kiểm checksum/completed marker/không chuyển database target và restore vào schema mới `cirvia_t317_validation_20261120_002`, migrate16→17, validate, replay0. Native tests dùng clone riêng `_001` trước đó.
- Main `cirvia` apply V17 lúc **20:40:25 +07:00**, executed1; Flyway validate pass. Helper yêu cầu backup-restore snapshot khớp main ngay trước apply và log test56/13 pass.
- Fingerprint tất cả cột/row cũ của **22 bảng** theo PK giữ nguyên; bỏ qua đúng cột story_id mới (đều null trên lịch sử cũ). **31 Like rows** giữ nguyên. Ba bảng mới rỗng sau migrate. Chỉ schema/Flyway history thay đổi trên DB chính, không test business DML ở main.

DB thực là MariaDB qua MySQL Connector/J compatibility prefix. SQL MySQL8 được cung cấp theo vendor mechanism hiện có, chưa chạy trên MySQL8 riêng. Không tắt CHECK/FK hoặc sửa Flyway config. Credential file tạm đã xóa; backup/artifact nằm vùng local ignored, không đưa vào Git.

## Test thực tế và evidence

Artifact `.guard/t31_7/`:

| Kiểm tra | Kết quả | Evidence |
|---|---|---|
| StoryIntegrationTest | 12/12, MariaDB V17 thật | native ảnh/video16s reject; decoded duration, privacy, quotas, claims, lease, exact expiry/stream, concurrent seen/reply, rollback/idempotency, cleanup và DB CHECK/FK |
| ChatRestIntegrationTest | 22/22 H2 | Regression REST/private media/ownership |
| ChatWebSocketIntegrationTest | 12/12, loopback HTTP/WS thật | Story reply và AUDIO; HEAD không body, Range, receiver-only events/unread, replay/reconnect/read/privacy |
| AudioPolicy / MediaInspector / Contract | 4/5/1 pass | Type/codec/tool bounds và root refs |
| Tổng Backend | **56,0 failure/error/skipped** | `backend-final.log`, `backend-s2.log`, `backend-reports/` |
| Contract + Story pagination bổ sung | **13/13**; không cộng trùng vào56 | `backend-contract-pagination.log`; kiểm root Chat9/Story9 refs và cursor hai tác giả |
| Flutter focused/regression | **160/160**, exit0 | `focused-tests.log`: Story35, Chat/voice99 và Feed/session/theme26 |
| Live Flutter repository + WS | **1/1**, exit0 | `live-flutter-test.log`: client thật, Backend thật, MariaDB clone `_001`, không mock HTTP/WS |

Backend chạy Maven offline qua SDK/dependencies có sẵn, Flyway disabled trong test app; migrate/validate làm riêng. Runner `run-backend.ps1`: `-Dtest=StoryIntegrationTest,ChatAudioPolicyTest,ChatMediaInspectorTest,ChatContractTest,ChatRestIntegrationTest,ChatWebSocketIntegrationTest`. Follow-up chọn StoryIntegrationTest,ChatContractTest. Fixture PNG và FFmpeg H.264/AAC/16s là bytes thật; credentials/JWT/body riêng tư không được print.

Flutter source mirror `.guard/t31_7/test-project`, PUB_CACHE/TEMP trên E, `test --no-pub --reporter expanded`; suite list gồm story_integration, story_viewer_frame, chat_voice, t31_6_chat_composer, chat_media/rest/realtime, t31_5_chat_cards, chat_layout, post_share, chat_entry_notifications, d1_home_branding, session_cache, t31_5_theme. Kiểm320/360/393 dp × Light/Dark ở200%, D1 thêm430dp/100–200%; gestures/IME/emoji/draft/expiry/stale responses/cancel/retry/private path/real crop/player dispose, menu xác nhận và focus qua revalidation.

Live test dùng `--dart-define=T317_LIVE_TEST=true` và API_BASE_URL loopback port tạm, guard yêu cầu fixture isolated. Ba users test chỉ tạo trên clone; real login/friendship, reserve/upload/publish/seen/private download, private Chat reply, live unread/read/UUID replay, delete/block/outsider denial và text history. Không JWT persisted; server test đã dừng, không thay JVM IDE đang chạy. Backend boundary tests dùng clock inject, không chờ24h hoặc dùng đồng hồ điện thoại.

Lỗi phát hiện và đã sửa:401 scope cho Story, rail overflow, buffer/descriptor lifetime khi crop, menu/dialog lifecycle, revalidation giữ input, route controller lifetime. Fixture test sửa charset UTF-8, history lookup và session timer teardown; D1 kiểm route tạo Story thật thay thông báo chưa khả dụng. Log đỏ giữ riêng, không sửa guard/snapshot để vượt kiểm tra.

Analyze cuối **exit0,0 error/warning**, còn5 info có trước ở report sheet/post_controller_test. Structure check pass. Audit baseline1.569 files: không path ngoài phạm vi, không file bị xóa;273 file bảo vệ (package/lock, Android, Web Admin, auth/Friends/reactions, migration cũ, scripts) giữ hash. Dart mirror khớp source; JSON refs/link docs và checksum backup hợp lệ. **mobile/build1.739→1.739 files,0 thêm/xóa/thay đổi size hoặc mtime**. Evidence `analyze.log`, `scope-audit.json`, `source-final-sha256.json`; không báo Android build/native hardware pass.

## File đổi

- Backend Stories: entity/repository/dto/service/controller và README trong `backend/src/main/java/vn/cirvia/stories`; thêm StoryIntegrationTest.
- Backend Chat: ChatController/ChatRangeFilter, ChatDtos, ChatMessage/Repository, ChatService, ChatMediaInspector; thêm PrivateMediaFacade và ChatStoryReferenceService; cập nhật Contract/WebSocket tests. SecurityConfig chỉ thêm entry point401 cho Stories.
- Hai file vendor `V17__stories_and_private_replies.sql`. Active root/Chat/Stories contracts, realtime/README, ADR0043/draft và các report trạng thái.
- Flutter Stories: domain/data/controllers/screens/widgets/README; Chat model/codec, ChatStoryRepliesController/StoryReplyCard và conversation integration; ApiClient thêm namespace Story private transport, DI/router/Feed nối repository/controller.
- Tests: story_integration_test, story_live_api_test, support/story_fixture và D1 fixture/route expectation. Không package/lockfile/Android/Web Admin/auth/reaction/friends source hoặc guard/script edits khác.

## Phần chưa nghiệm thu thiết bị

Không Android build/run/clean, Gradle/emulator/Kotlin compilation hoặc cài APK, không tạo lại mobile/build. Còn kiểm gallery/camera permissions trên máy thật, codec/VideoPlayer lifecycle/audio focus, IME/TalkBack và hai thiết bị. Host-side automated QA không thay native/device QA. Cần dùng Flutter có codec STORY_REPLY cùng Backend mới; JVM IDE cũ cần restart để nạp module Stories. Task không tự tắt/restart IDE hoặc triển khai service bên ngoài workspace. Không chuyển T32.
