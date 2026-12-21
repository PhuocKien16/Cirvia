# T31.6 — Chat Composer Polish + Voice Messages

> **Cập nhật sau phê duyệt 0042:** Backend AUDIO, recorder/preview/send/play Flutter và V16 đã được triển khai; V16 đã áp dụng sau backup/restore verification. Kết quả cuối: **48/48 Backend, 99/99 Flutter**, analyze 0 error/warning, 5 info cũ. Xem [báo cáo triển khai Voice cuối](t31_6-voice-implementation.md). Nội dung bên dưới giữ checkpoint composer **trước phê duyệt** để đối chiếu từng giai đoạn; trạng thái chờ duyệt cũ không còn áp dụng cho 0042.

Ngày: 20/11/2026, Asia/Bangkok. Dùng prompt **Chat/Voice mới** `Cirvia_T31_6_Chat_Composer_Voice_Messages_Codex.md`; task này khác T31.6 comment/reactions đã hoàn tất ở ADR 0041. Đã đọc prompt `Cirvia_T31_7_Stories_24h_Instagram_Style_Codex.md` và nhận ảnh Story Viewer có ô “Trả lời tin...” để dùng khi đến T31.7.

| Phần | Trạng thái | Kết quả |
|---|---|---|
| T31.6 A — Composer | DONE | Ảnh/video + micro bên trái, emoji suffix bên phải trong input, Send luôn bên ngoài bên phải; Light/Dark |
| T31.6 B — Ghi âm/preview/gửi/phát voice | BLOCKED chờ duyệt | Backend/DB chưa hỗ trợ AUDIO; chưa cài recorder, chưa xin quyền, chưa có luồng voice giả |
| Audit và phương án API/schema | DONE đề xuất | ADR 0042-A cho Backend; 0042-B xin duyệt Flyway V16 riêng |
| Kiểm thử phần đã sửa | DONE | 75/75 Flutter focused tests; analyze 0 error/warning, 5 info cũ; structure check pass |
| Android native QA | CHƯA CHẠY | Không build/run/clean/Gradle/emulator, không tạo lại mobile/build |
| T31.7 Stories | CHƯA BẮT ĐẦU | Chờ T31.6 hoàn tất đầy đủ theo chỉ dẫn mới nhất; không bắt đầu T32 |

**T31.6 tổng thể là PARTIAL, chưa được coi là hoàn thành voice.**

## Thay đổi đã thực hiện

Sửa composer chuẩn trong ChatConversationScreen, dùng theme Cirvia và Electric Blue `#2563EB` có sẵn. Ảnh/video và micro nằm cạnh nhau ngoài bên trái; emoji chuyển vào `InputDecoration.suffixIcon`; Send giữ ngoài bên phải, kể cả khi đang nhập chữ hoặc đang gửi. Vùng chạm ít nhất 44 dp và input có vùng editable riêng, không bị suffix che. Giữ multiline, keyboard insets/SafeArea, focus, selection và Unicode emoji picker hiện có.

Micro hiện rõ ở trạng thái **disabled**, tooltip “Ghi âm tin nhắn thoại (chưa khả dụng)”. Không giả rằng nút đã ghi/gửi được, không mở luồng dựng sẵn không có persistence. Khi Backend/schema được duyệt và workflow thật có mặt mới bật recording. Attachment cũng giữ vị trí disabled nếu một composition không được inject media controller; ứng dụng có controller vẫn dùng gallery menu hiện có.

Send theo dõi text controller: text trống/whitespace hoặc quá 2.000 Unicode code points thì disabled. Queue ảnh/video đã chọn vẫn gửi được không cần caption, giữ hành vi T29. Khóa submit khi đang gửi và hiển thị loading ở chính nút Send; nhấn trùng chỉ gọi controller một lần. Bản nháp nhập tiếp không bị kết quả gửi trước ghi đè; tin gửi lỗi giữ cơ chế pending/retry hiện có với clientMessageId cũ.

Không đổi text bubble hoặc thêm khung xanh quanh ảnh/video/Shared Post Card. Không sửa domain/repository/controller Chat, router, auth, realtime/unread, Notifications, Friends, Reactions hoặc các module khác.

## Audit API/Entity và phần còn thiếu

Đã đối chiếu ChatMessage/ChatAttachment, repositories/services/controllers, ChatDtos, ChatInput, ChatMediaInspector/PrivateChatStorage, WS AFTER_COMMIT publisher, Flutter enum/codec/model/repository, manifest/pubspec và active Chat contract, V14/V15.

- TEXT/IMAGE/VIDEO/SHARED_POST đang được hỗ trợ; không AUDIO/VOICE trong Flutter hoặc ChatInput.
- Upload chỉ nhận ảnh hoặc video MP4 có track video H.264. `audioCodec` hiện có chỉ mô tả AAC bên trong video, không phải khả năng nhận file voice.
- V14 chặn AUDIO bằng ba CHECK; READY metadata buộc width/height, trong khi audio không có dimensions.
- Hiện chưa có recorder dependency hay Android RECORD_AUDIO. Không sửa package/manifest khi chưa có workflow được chốt.
- Có thể dùng lại private upload, SHA-256, TTL/lease, attachment claim, idempotency, sequence/read/unread và event WS. Không cần bảng tin nhắn hoặc storage thứ hai.

Các route thật vẫn được dùng, không đổi hợp đồng đang chạy:

```text
GET/POST /api/v1/conversations
GET      /api/v1/conversations/{id}
GET/POST /api/v1/conversations/{id}/messages
PATCH    /api/v1/conversations/{id}/read
POST     /api/v1/conversations/{id}/attachments
PUT      /api/v1/conversations/{id}/attachments/{attachmentId}/content
GET      /api/v1/conversations/{id}/attachments/{attachmentId}
GET/HEAD /api/v1/conversations/{id}/attachments/{attachmentId}/content
GET      /api/v1/conversations/{id}/shared-posts
```

WebSocket Chat v1 vẫn chỉ đồng bộ metadata sau commit và REST resync. Không binary qua WS, BLOB MySQL, public audio URL hoặc mock runtime.

## Hai phê duyệt cần thiết để tiếp tục voice

1. **0042-A — Backend:** mở rộng type AUDIO trên route hiện có; `audio/mp4` AAC-LC/M4A audio-only, đề xuất tối đa **120 giây / 10 MiB**; probe/decode thật; duration thật và dimensions null; quyền gửi/đọc, private media, realtime/unread/notification preview và idempotent retries theo Chat hiện có.
2. **0042-B — Flyway V16 riêng:** chỉ thay `chk_chat_media_type`, `chk_chat_ready_metadata`, `chk_chat_message_shape` trên hai bảng hiện có; không thêm bảng/cột hoặc sửa V14/V15. Backup và kiểm tra database thử nghiệm trước apply trong phạm vi được owner duyệt.

Đề xuất review: [ADR 0042](../decisions/0042-t31_6-chat-composer-voice-proposal.md) và [API draft có ví dụ request/response](../../contracts/proposed/t31_6-chat-voice.md). Cả hai **CHƯA DUYỆT**. Chưa tạo file migration, chưa chạy DDL/Flyway, chưa sửa Backend hoặc active OpenAPI. Yêu cầu chờ phê duyệt đến trực tiếp từ chỉ dẫn người dùng và phần Backend dependency gate của prompt mới.

## Kiểm thử thực tế

SDK/dependencies đã có sẵn; dùng `dart.exe flutter_tools.snapshot --suppress-analytics`, source mirror `.guard/t31_6_voice/test-project` trên E, PUB_CACHE/TEMP trên E. Không pub get/nâng package hoặc Android toolchain.

```text
flutter test --no-pub --reporter expanded
  test/t31_6_chat_composer_test.dart test/chat_layout_test.dart
  test/chat_media_test.dart test/chat_rest_test.dart test/chat_realtime_test.dart
  test/t31_5_chat_cards_test.dart test/post_share_test.dart
  test/chat_entry_notifications_test.dart

flutter analyze --no-pub --no-fatal-infos .guard/t31_6_voice/test-project
python scripts/check_structure.py
```

Kết quả: **75 passed, 0 failed, exit 0**. Evidence `.guard/t31_6_voice/focused-tests.log`.

19 test mới kiểm thứ tự/vị trí icon và suffix, vùng editable không chồng emoji, touch targets, input multiline/keyboard ở **320/360/393 dp, text scale 100%/200%, Light/Dark**, blank/whitespace/Unicode limits, thay selection bằng emoji không auto-send, đổi theme giữ draft, keyboard toggle, duplicate taps, draft tiếp theo, lỗi pending/retry, gallery menu/media không caption, revoke quyền và nút disabled không tạo action giả.

56 test hồi quy kiểm REST/codec và media upload streaming/auth/retry, emoji grapheme, realtime/dedupe/read/unread, T31.5 text/media cards, Share Post và Chat entry/Notifications. Fixtures/MockClient chỉ ở test; không kết luận đây là QA Android hoặc Backend voice đã chạy.

Analyze **exit 0, 0 error, 0 warning**, 5 info có trước: hai withOpacity, hai Radio deprecated trong report sheet, một prefer_const trong post_controller_test. Evidence `.guard/t31_6_voice/analyze.log`. Structure check pass. Không chạy test Backend trong phần này vì Backend chưa được duyệt và không thay đổi.

## Phạm vi / file thay đổi

- [chat_conversation_screen.dart](../../../mobile/lib/features/chat/presentation/screens/chat_conversation_screen.dart) — file source có sẵn duy nhất được sửa: composer và khóa submit.
- [t31_6_chat_composer_test.dart](../../../mobile/test/t31_6_chat_composer_test.dart) — mới, 19 test.
- [0042-t31_6-chat-composer-voice-proposal.md](../decisions/0042-t31_6-chat-composer-voice-proposal.md) — mới, audit và phạm vi Backend/Flyway xin duyệt riêng.
- [t31_6-chat-voice.md](../../contracts/proposed/t31_6-chat-voice.md) — mới, hợp đồng đề xuất, chưa active.
- Báo cáo này.

Baseline/SHA-256 tại `.guard/t31_6_voice/baseline.json`; scope audit trong cùng thư mục. Backend/migrations, active contract, mobile domain/data/controllers/router/core/shared theme, Android, pubspec/lockfile, Web Admin và scripts/rules không đổi. Giữ nguyên toàn bộ công việc chưa commit có trước. Inventory `mobile/build` giữ nguyên **1.739 file**, không thêm/xóa/đổi metadata trong phần việc này; output test/analyze nằm ở source mirror, không dùng APK có sẵn làm bằng chứng nghiệm thu.

## Manual QA còn lại

- [ ] Sau khi được phép chạy Android: xác nhận bố cục, menu ảnh/video, suffix emoji/caret, keyboard/SafeArea, chữ lớn, Light/Dark và TalkBack trên thiết bị.
- [ ] Sau khi đủ duyệt Backend/V16 và triển khai: quyền mic deny/permanent deny, start/stop/cancel/max duration, preview/play/pause/progress, xác nhận gửi, cleanup khi background/đổi phiên, lỗi upload/retry, hai tài khoản receive/realtime/unread và audio còn phát sau restart.
- [ ] Kiểm quyền người thứ ba/guest, block/hủy bạn, auth revoke, file thiếu, corrupt codec/size/duration và media Range. Không coi checklist này là đã test pass.
- [ ] Chỉ sau khi T31.6 đầy đủ hoàn tất mới bắt đầu S1 T31.7, đề xuất API/schema Story và private Story reply đúng ảnh tham chiếu; xin duyệt riêng trước Backend/migration Story.
