# T31.6 — Voice Messages sau phê duyệt 0042

Ngày: 20/11/2026, Asia/Bangkok. Owner đã duyệt riêng **Backend 0042-A** và **V16, áp dụng sau backup**. Báo cáo này cập nhật checkpoint composer trước phê duyệt; không phải task T31.6 comment/reactions của ADR 0041.

| Task/phần | Trạng thái | Kết quả |
|---|---|---|
| T31.6 composer | DONE | Ảnh/video + micro ngoài bên trái; emoji trong input bên phải; Send luôn ngoài bên phải; Light/Dark, draft và chống double-send |
| T31.6 Backend AUDIO | DONE | Private upload/persist/read/Range, duration thật, quyền/idempotency/WS/unread trên Chat hiện có |
| T31.6 Flutter voice | DONE mã nguồn/autotest | Permission theo thao tác, ghi/dừng/hủy, nghe lại/play/pause/seek, xác nhận gửi/retry, audio card, lifecycle/session cleanup |
| V16 | APPLIED sau backup | Validation database và database chính lên V16; validate/replay/preservation pass |
| Kiểm thử tự động | PASS | **48 Backend**, **99 Flutter**, analyze 0 error/warning và 5 info cũ |
| Android native/device QA | CHƯA CHẠY | Không Android build/run/clean, Gradle/emulator hoặc cài APK; recorder/manifest cần một lần build được user cho phép để nghiệm thu thiết bị |
| T31.7 | Đã triển khai sau phê duyệt riêng 0043-A/0043-B | [Báo cáo T31.7](t31_7-stories-implementation.md); Backend/Flutter API thật, V17 sau backup/restore, automated QA; chưa Android build/device QA |

## Kết quả triển khai

Type `AUDIO` dùng đúng luồng T27: reserve → binary PUT với length/SHA-256 → probe + full decode → READY → attach và commit message. MIME audio/mp4, một stream AAC-LC, không video/data/subtitle/cover-art/external references; tối đa 120 giây/10 MiB, mono/stereo, sample rate 8–48 kHz. Server kiểm cả duration container/stream và decoded duration qua FFmpeg progress; không tin duration hoặc extension do client khai. Probe/decode giữ timeout/slot/output/file-protocol bounds hiện có.

Attachment có width/height/rotation null cho AUDIO, duration/size thật; ảnh/video vẫn dimensions dương. AUDIO yêu cầu attachment của chính sender/conversation, body/sharedPostId null; không caption lẫn vào voice. Hợp đồng [chat.openapi.json](../../contracts/chat.openapi.json) v1.2.0 mở enum/MIME/nullable dimensions; tám paths giữ nguyên, không endpoint/storage/message table mới.

Giữ quyền T27: gửi mới cần hai tài khoản ACTIVE, ACCEPTED và không block hai chiều; staged chỉ uploader đọc, peer chỉ sau message commit; participant ACTIVE vẫn được đọc lịch sử đã gửi sau block/hủy bạn. Third party/admin không bypass. GET/HEAD/Range có JWT mỗi request, private/no-store/nosniff, filename m4a do server tạo; không URL public/token query/storage key trong DTO. Reuse clientUploadId/clientMessageId/unique keys và sequence/read cursors; replay không tăng unread hoặc phát event trùng. MESSAGE_CREATED/CONVERSATION_UPDATED gửi metadata sau commit; preview “Đã gửi một tin nhắn thoại”.

Flutter native recorder là MethodChannel + Android MediaRecorder, AAC/MPEG-4 mono/44.1 kHz/96 kbit/s. Không thêm package/lockfile. Chỉ hỏi RECORD_AUDIO khi nhấn micro, có deny/permanent deny và mở Cài đặt do user chọn. Native dùng private cache/owner lease, stop ở 119 giây để chừa AAC padding dưới giới hạn server. Không waveform giả. File deletion kiểm canonical directory/owner, không nhận path public tùy ý. Native onStop và Flutter route/lifecycle/session dừng capture, không background recording service.

Controller tách khỏi widget; không HTTP/native capture trực tiếp trong widget. Sau dừng có preview/player thực, không auto-send; draft text giữ riêng. Preview/send/retry có loading/lỗi/hủy; retry dùng cùng upload/message key. Cancel khi upload không bị coi là gửi thành công; khi đang commit message nút Hủy bị khóa vì không thể thu hồi commit chưa xác định. Xóa file cục bộ khi hủy/confirm hoặc đổi phiên; staged bytes server hết hạn/cleanup theo T27 nếu chưa attach.

Audio card dùng player/progress/duration/seek thật, không text bubble xanh bao ngoài. Tái sử dụng video_player texture hiện có cho audio-only (đã kiểm mã ExoPlayer plugin được cài, không gọi platform-view video-format path); preview local file, tin đã gửi dùng private headers/path và revalidate metadata trước play. Chỉ một audio phát trong conversation; pause khi rời route/background, không auto-resume; session end dispose player và loại response cũ. [Tham chiếu MediaRecorder](https://developer.android.com/reference/android/media/MediaRecorder) và [runtime permission](https://developer.android.com/training/permissions/requesting) được đối chiếu khi triển khai adapter.

## Backup / V16 / dữ liệu thật

V16 chỉ thay ba CHECK: `chk_chat_media_type`, `chk_chat_ready_metadata`, `chk_chat_message_shape`; không thêm bảng/cột/index, không sửa V14/V15, không tắt FK/CHECK. Hai file vendor MySQL/MariaDB theo cơ chế Flyway locations đã có. Database thực ở môi trường này là MariaDB qua MySQL Connector/J; bản MySQL SQL được cung cấp, chưa apply/test trên MySQL 8 riêng trong task này.

Backup cuối trước apply:

- `.local-backups/t31_6_audio/cirvia-before-v16-20261120-135151.sql`, **98.153 bytes**.
- SHA-256: `EE89253B48945AB09C6EA1E409E936D4B78DEADDF34F4B40110A992A330FA5E7`.
- Đã kiểm checksum/completed marker và không có CREATE/DROP DATABASE/USE chuyển target; đã khôi phục backup vào schema riêng `cirvia_t316_audio_validation_20261120_001` để xác minh đọc/restore được.
- Native API/constraint tests chạy trên clone riêng; sau đó tạo backup mới và restore/migrate lại clone trước apply chính. Snapshot chính còn khớp snapshot backup-restore ngay trước apply; helper từ chối nếu backup không còn current hoặc test Backend chưa pass.
- V16 apply database chính `cirvia` lúc **13:53:06 +07:00**, Flyway validate thành công. Clone replay migrate=0; main migration executed=1.
- **22 bảng ứng dụng** có counts và SHA-256 toàn bộ cột/row theo PK giữ nguyên trước–sau; 31 Like rows giữ nguyên. Không DML dữ liệu nghiệp vụ ở database chính; chỉ ba CHECK và lịch sử Flyway thay đổi.

Evidence `.guard/t31_6_audio/backup-manifest.json`, `isolated-migration.json`, `isolated-final-migration.log`, `live-migration.json`, `live-migration.log`. Backup/config không được đưa vào Git; file credential tạm đã xóa trong finally. Không print credentials, token, body tin nhắn hoặc private paths.

## Kiểm thử thực tế

Maven offline trên JDK/SDK/dependencies có sẵn, Flyway tắt trong test app. Schema migration được thực hiện riêng theo quy trình backup ở trên.

| Suite | Kết quả | Môi trường |
|---|---|---|
| ChatAudioIntegrationTest | 5/5 | MariaDB clone V16, real AAC-LC bytes/probe/decode/private storage/JWT/DB CHECK |
| ChatRestIntegrationTest | 22/22 | H2, regression T27 REST/media |
| ChatWebSocketIntegrationTest | 11/11 | Loopback HTTP + authenticated WebSocket thật trên H2, gồm AUDIO/HEAD/Range/reconnect |
| ChatAudioPolicyTest | 4/4 | Type/shape/size/duration/null dimensions/tools fail-closed |
| ChatMediaInspectorTest | 5/5 | Regression image/video/input/timeout |
| ChatContractTest | 1/1 | Root OpenAPI refs |

**Tổng 48 tests, 0 failure/error/skipped, BUILD SUCCESS.** Command selection: `mvn -o -f backend/pom.xml -Dspring.flyway.enabled=false -Dtest=ChatAudioIntegrationTest,ChatAudioPolicyTest,ChatMediaInspectorTest,ChatContractTest,ChatRestIntegrationTest,ChatWebSocketIntegrationTest test`. Runner chỉ cấp URL test prefix riêng cho native Audio suite. FFmpeg tạo fixture AAC-LC/M4A nhỏ thật và MP3-in-MP4 sai codec; video fixture thật dùng lại T27. Không mock runtime.

Kiểm đầy đủ reserve/staged-peer denial, metadata/nullable fields/duration, corrupt/type/codec/video disguise/oversize, ownership/guest/third-party/admin, send/replay/claim/expired upload, DB CHECK reject caption/fake dimensions/null codec/duration, unread/read, private GET/HEAD/Range 200/206/416, block cấm gửi nhưng giữ lịch sử, WS receiver-only/dedupe/reconnect. HTTP HEAD thật không có body (MockMvc chỉ kiểm header, không giả định container suppression trong harness). Evidence `backend-mariadb.log`, `backend-reports/` dưới `.guard/t31_6_audio`.

Flutter trên source mirror `.guard/t31_6_audio/test-project`, `PUB_CACHE/TEMP` trên E, không pub get/nâng package hoặc Android toolchain:

```text
flutter test --no-pub --reporter expanded
  test/chat_voice_test.dart test/t31_6_chat_composer_test.dart
  test/chat_media_test.dart test/chat_rest_test.dart test/chat_realtime_test.dart
  test/t31_5_chat_cards_test.dart test/chat_layout_test.dart
  test/post_share_test.dart test/chat_entry_notifications_test.dart
flutter analyze --no-pub --no-fatal-infos .guard/t31_6_audio/test-project
python scripts/check_structure.py
```

Gọi qua `dart.exe flutter_tools.snapshot --suppress-analytics` của SDK hiện có. **99/99 pass**, exit 0. Trong đó 22 voice tests kiểm codec/real REST mapping/private headers, permission on-demand/denied/permanent, stop/preview/cancel/max event, limits/file cleanup, late permission/stop/session responses, retry stable IDs, double-confirm, background/pause/seek/current auth, Native channel arguments, voice workflow và draft ở **320/360/393 dp, Light/Dark, chữ 200%**, received card không khung text xanh. Recorder/player hardware được fake **chỉ trong test**; widget test dùng runAsync đúng cho file I/O thực. 19 composer tests và 58 tests hồi quy khác đều pass.

Analyze **0 error, 0 warning**, 5 info có trước trong report sheet/post_controller_test; structure check pass. Các file Dart của T31.6 khớp source mirror đã test; khung Story Viewer/test mới hơn được kiểm riêng tại `.guard/t31_7_ui` (11/11 và analyze toàn source). Evidence `focused-final-tests.log`, `analyze-final.log`, `scope-audit.json` cùng thư mục. Không báo Android build hoặc native hardware pass.

## File đổi sau phê duyệt

- Backend Chat: `policy/ChatInput.java`, `dto/ChatDtos.java`, `media/ChatMediaInspector.java`, `controller/ChatController.java`, `README.md`.
- Migrations: `backend/src/main/resources/db/vendor/{mariadb,mysql}/V16__chat_audio_messages.sql`.
- Backend tests: thêm `ChatAudioIntegrationTest.java`, `media/ChatAudioPolicyTest.java`; thêm case AUDIO vào `realtime/ChatWebSocketIntegrationTest.java`.
- Flutter Chat domain/data: `domain/models/chat_models.dart`, `domain/repositories/chat_media_repository.dart`, thêm `domain/repositories/voice_recorder.dart`, `data/chat_codec.dart`, `data/repositories/chat_api_repository.dart`, thêm `data/native/android_voice_recorder.dart`.
- Flutter controllers: `chat_media_controller.dart`, thêm `chat_voice_controller.dart` và `chat_audio_controller.dart`.
- Flutter widgets/screens: `chat_conversation_screen.dart`, `chat_media_tile.dart`, `chat_media_queue.dart`, thêm `chat_voice_panel.dart`, `chat_audio_card.dart`; feature README.
- Router chỉ thêm injection voice controller cho Android trong `mobile/lib/app/router/app_router.dart`, không đổi route/guard/navigation policy.
- Android: `AndroidManifest.xml` thêm RECORD_AUDIO, `MainActivity.kt` nối adapter/lifecycle, thêm `VoiceRecorderBridge.kt`.
- Tests Flutter: thêm `chat_voice_test.dart`, cập nhật `chat_media_test.dart` fixture để triển khai interface audio.
- Contracts/docs: Chat active JSON/realtime/README, ADR 0042/draft đã duyệt, báo cáo composer checkpoint và báo cáo này. T31.7 S1 thêm ADR 0043 + draft/report và khung Story Viewer/test độc lập; không Backend/schema/route hoặc hành vi Story nối vào app.

## Giới hạn nghiệm thu

Không Android build/run/clean, Gradle, emulator, Kotlin/Android compilation hoặc cài APK. Thay manifest/native bridge **không có hiệu lực chỉ bằng hot reload**: cần lần build được người dùng cho phép để nạp và test trên thiết bị. Còn kiểm micro thật, deny/permanent denial thực, AAC device codec/stop limit, audio focus/call interruption/IME/TalkBack, hai thiết bị send/receive/play/restart. Flutter tests xác nhận state/integration, không thay cho native QA.

Backend đang chạy từ phiên IDE cũ cần restart để nhận mã AUDIO mới; task không tự dừng tiến trình IDE hoặc triển khai service ngoài workspace. Database đã ở V16, client TEXT/IMAGE/VIDEO/SHARED_POST tiếp tục dùng hợp đồng cũ. Không sửa Web Admin, Friends/Reactions, auth/CI/guard, pubspec/lockfile hoặc tạo lại mobile/build. Không tự chuyển T32.
