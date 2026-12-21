# T32 — Ma trận kiểm thử thực tế

Ngày 21/11/2026 (UTC+07). **TESTED_MOCK không phải LIVE_PASS.** Không cộng các lượt chạy lặp thành số ca độc lập. JSON bằng chứng được làm sạch tại [evidence/t32](evidence/t32/execution-summary.json); log đầy đủ nằm `.guard/t32`, không chứa credential được xuất sang tài liệu.

## Các lệnh và kết quả

Maven executable dùng đường dẫn cài IntelliJ trong `backend/target/t25a/maven-path.txt`, chạy từ `backend`. Tất cả lượt H2 dùng profile test của suite, không import secrets local. Các lỗi lượt đầu được giữ lại để đối chiếu.

| ID | Lệnh / điều kiện | Kỳ vọng → quan sát | Trạng thái |
|---|---|---|---|
| B01 | `mvn -Dtest=PushIntegrationTest#tokenHeartbeatAfterEventMustNotLosePendingPush test` trước sửa | Heartbeat giữ eligibility → timestamp thay đổi, FAIL 1/1 | FAIL đã tái hiện, source đã sửa |
| B02 | Push/Gateway lượt đầu sau heartbeat fix | Chat gateway outage được thử một lần → PENDING/attempts=0 trong 1 ca, 16/17 còn lại qua | FAIL, đã điều tra precision |
| B03 | Push + Gateway + payload + disconnect lúc bổ sung test | 29 ca → 1 fail ở predicate async, 4 error ở serializer test; sửa narrow resolver và dùng serializer SDK | FAIL lượt đầu, đã sửa |
| B04 | Cùng 4 suite trước mở rộng reverse/converter | 29/29, không skip | TESTED_MOCK PASS |
| B05 | `mvn -DargLine=-Xmx1536m ... test` toàn Backend | 448 tổng; **430 thực thi PASS, 18 SKIPPED**, 0 fail/error; 8m57s | PASS trong phạm vi ca đã chạy |
| B06 | `mvn -Dtest=PushIntegrationTest,FirebasePushGatewayTest,FirebasePushMessageTest,ClientDisconnectResolverTest,AdminReportReviewIntegrationTest test` | 41/41; có Chat reverse, converter abort/next response, Reports nested snippet | TESTED_MOCK PASS |
| B07 | Cùng Push tests trên MariaDB fixture riêng trước sửa wire time | 31 tổng, **3 FAIL**: no-backfill và rollback ACCEPT/REJECT bị lẫn sự kiện cũ | FAIL, không đổi thành PASS hồi tố |
| B08 | Probe read-only timestamp JDBC | `01:02:03.123456` → Timestamp binding mất phần lẻ, string binding giữ đủ 6 chữ số | PASS chẩn đoán, xem temporal-probe.json |
| B09 | Push tests sau UTC text binding trên H2 và MariaDB fixture | **31/31 H2, 31/31 MariaDB**, 0 fail/error/skip, gateway mock. H2 trung gian có 1 fail do fixture ép retry bằng Timestamp theo timezone JVM; đã dùng mốc quá hạn cố định, giữ nguyên kiểm 5 invocations/DEAD | TESTED_MOCK PASS |
| B10 | Native-media subset với FFmpeg/fixture đã có: `ChatAudioIntegrationTest`, MP4 REST và image/video/audio WebSocket methods | 8 tổng: **7 PASS, 1 skip** (V16 constraint cần DB riêng). Probe/decode/HTTP/HEAD/Range/WebSocket chạy thật trên host; không phải emulator | PASS ca đã chạy |
| M01 | `flutter test --no-pub test/t31_10_push_test.dart --reporter expanded` | 15/15 trước thêm server-status case; platform/repository mock | TESTED_MOCK PASS |
| M02 | `flutter test --no-pub --reporter expanded` trên mirror E: lượt đầu | 749 PASS, 1 skip, 2 fail: cache-counter và Settings tap bị AppBar che | FAIL đã sửa |
| M03 | Sau bổ sung fixture/touch target | 33 PASS, 1 fail: cache sau account switch vẫn null → sửa await counters trong production | FAIL dẫn đến bản sửa badge |
| M04 | Full Flutter suite sau sửa counter | **751 PASS, 1 skip**, 0 fail; 16 test FCM nằm trong tổng này | TESTED_MOCK PASS |
| M05 | `flutter analyze --no-pub` lượt cuối | 0 error, 0 warning, **8 info**, exit **1**. 3 Firebase token API deprecated, 4 report widget deprecated, 1 const test | PARTIAL, không báo analyze sạch |
| W01 | `npm.cmd test -- --run` sau placeholder fix | 119/119 ở 12 file | PASS |
| W02 | `npm.cmd run build` | Vue typecheck + Vite thành công; warning chunk >500 kB | PASS kèm warning |
| A01 | Một `flutter build apk --debug --no-pub --target-platform android-x64 ... -v` | :app:packageDebug thành công, 90,4s; có stacktrace/info | PASS packaging |
| A02 | Kiểm ZIP và nội dung artifact | ZIP hợp lệ, native Firebase/channel/manifest và Dart opt-in/status method có trong APK | PASS artifact, không thay OS receipt |
| A03 | `adb devices -l`, thử `adb reconnect offline` ban đầu | 5556 offline, 5554 không có | BLOCKED ban đầu; đã giải quyết trong live continuation bên dưới |
| D01 | DB chính read-only trước/sau | V20 success; 0 registry, 3 event, 0 delivery; không trùng token/installation | PASS read-only, không chứng minh live delivery |
| S01 | `git diff --check` toàn working tree | Có blank line EOF ở `project/prompts/MOBILE-UI.md` đã có trước baseline T32 | FAIL có sẵn, giữ nguyên ngoài task |

## Ca FCM tự động theo từng producer

| Ca | Cách kích hoạt thật trong test fixture | Expected/observed được assert |
|---|---|---|
| Friend request created | POST `/friends/requests` hai lần | Một durable FRIEND; đúng receiver, hai token receiver, không token sender; request trùng 409 không tạo push mới |
| Post reaction added | PUT reaction self rồi actor, PUT lặp | Self không event; actor tạo POST_REACTION cho author; retry không thêm; resolve đúng post, actor tap 404 |
| Chat message created | Friendship thật qua REST, send A→B và B→A | Chỉ token recipient từng chiều; replay không thêm event; private text không nằm payload; lỗi gateway không mất tin |
| Appeal finalized ACCEPTED | HIDE test content, submit, review rollback rồi review commit/replay | Chỉ final outcome push, restore atomic, inbox APPEAL_ACCEPTED đúng owner; Admin/peer resolve 404 |
| Appeal finalized REJECTED | Cùng quy trình, outcome REJECTED | Không push trước commit; nguồn còn hidden, APPEAL_REJECTED inbox đúng owner; replay không lặp |
| Token heartbeat | Registry → event → sync lại cùng token | Giữ registered_at; event chờ không mất |
| Ownership generation | Token owner A → event cho B → token chuyển B | Không backfill event trước ownership mới; revoke từ owner cũ không thu hồi owner mới |
| Invalid/unavailable | Gateway UNREGISTERED/RETRY/runtime exception | Invalidate đúng generation, không ảnh hưởng token khác; bounded 5 attempts, không rollback source |
| Foreground/tap/login | Flutter stream mock + REST repository mock | Hint dedup, giữ counters server; login/recipient trước resolve, không mở post hidden; route đúng bốn loại |

Backend source/inbox/transaction/JWT/SQL là thật trong fixture; Firebase gateway là mock. Flutter VM tests không chạy GMS, Android permission thực hoặc notification tray.

## Phần skip và giới hạn

Backend full suite có 18 skip: các migration MySQL riêng, MySQL restart, native audio/video fixtures chưa khai báo trong lượt đó, browser bridge flag và một số concurrency/vendor-only constraints. Danh sách tên/lý do đầy đủ trong `backend-suite-results.json`. Một số test Story có early-return khi thiếu DB fixture dù runner không ghi SKIP; không coi đó là kiểm native video/V17 trên MySQL.

Sau đó đã chạy lại riêng 7 ca audio/video từng skip với `.guard/t31_6_audio/voice-fixture.m4a`, `wrong-mp3.mp4`, `backend/target/t27/video-h264-aac.mp4` và FFmpeg/ffprobe tại `.tools/ffmpeg`. Các ca này PASS, SQL V16 vẫn skip. Không cộng số skip của lượt full thành PASS hồi tố.

Lượt full Backend diễn ra trước thay đổi cuối về UTC wire time; lượt focused 31 ca trên cả H2 và MariaDB kiểm lại đúng source cuối của module push. Reports 10 ca không bị thay production source ở bước cuối. Không khẳng định đã chạy full suite lần thứ hai sau chỉnh serialization.

Flutter 1 skip là live Story API yêu cầu `T317_LIVE_TEST`; không tự bật bằng tài khoản/dữ liệu thật. Lượt đầu chưa có device online; lượt tiếp tục đã có receipt/tap, xem bảng bên dưới. Ma trận live từng event và điều kiện nâng trạng thái: [T32_FCM_TWO_EMULATOR_E2E.md](T32_FCM_TWO_EMULATOR_E2E.md).

Sandbox ban đầu chặn esbuild `spawn EPERM` và làm Dart formatter không tiến triển. Đã dừng đúng cây formatter T32, chạy formatter/test/build với quyền subprocess phù hợp; không đổi policy/rule, không dừng IDE/emulator. Kết quả lệnh sau mới là bằng chứng PASS. Android build chạy đúng một lần, không clean.

## Live continuation sau khi chủ dự án cung cấp đúng credential path

Không chạy lại toàn bộ các suite cũ trong continuation; production source giữ nguyên sau UTC fix. Gateway dưới đây là Firebase Admin thật, domain REST/SQL thật trong schema QA riêng, recipient dùng UI native. Cùng APK đã cài trên cả hai AVD; không build lần hai.

| ID | Thực thi / expected | Observed | Trạng thái |
|---|---|---|---|
| L01 | Credentials Google preflight | Validate-only accepted, 0 message delivered; không dùng làm OS proof | LIVE_FCM_VALIDATE_ONLY_PASS |
| L02 | A/B UI login, opt-in, Android permission, token SDK | Hai fingerprint khác nhau, API owner đúng; hash APK A/B khớp | LIVE_PASS prerequisite |
| L03 | Friend A→B Home; pending retry | Event #1 ACCEPTED/SENT, card HIGH, tap Requests có A; retry 409 một event | LIVE_PASS |
| L04 | B self reaction, A LOVE + retry | Chỉ event #3 cho author B; card rồi tap đúng post #1 | LIVE_PASS |
| L05 | Chat A→B, B→A Home; clientMessageId replay | Event #4/#12, card generic, tap conversation #1 đúng A/B, replay 200 không thêm event | LIVE_PASS hai chiều |
| L06 | Admin ACCEPT B appeal | Event #6, OS card/tap decision #1/appeal #1 accepted, nguồn PUBLISHED; A GET source 200 | LIVE_PASS |
| L07 | Admin REJECT appeal khác | Event #8, OS card/tap decision #3/appeal #2 rejected, nguồn HIDDEN; A GET source 404 | LIVE_PASS |
| L08 | Foreground và inbox split | HIDE #5/#7 và Chat #9 accepted, không OS banner; Tất cả có outcomes, Tin nhắn unread=1 riêng | LIVE_PASS ca đã đo |
| L09 | App process đóng, package stopped=false, không force-stop | A event #13: card, tự restore session rồi tap đúng chat. B lượt trước mất emulator, không tính PASS | LIVE_PASS trên A; B interrupted |
| L10 | Recipient IDOR sau source commit | A/Admin resolve event B 404; A đọc decision/appeal B 404; review replay không lặp | LIVE_HTTP_PASS |
| L11 | Media 3.147.775 bytes, auth/Range, TCP reset | GET/HEAD 200, Range 206, anonymous 404; reset xong health 200/Range 206 | LIVE_NETWORK_PASS trên host |
| L12 | DB chính read-only sau restart/lượt live | V20, 0 registry/3 event/0 delivery như trước; fixture nằm schema riêng | PASS |

[Ảnh và từng bước](T32_FCM_TWO_EMULATOR_E2E.md), [machine-readable results](evidence/t32/live-fcm-status.json), [HTTP audit](evidence/t32/live-domain-audit.json). Các ca media/voice/Story/logout/switch/multi-device native đầy đủ chưa chạy lại; không chuyển automated PASS sang native PASS.

Gián đoạn thật: emulator ANR/thiếu RAM khi chạy đồng thời; B mất process trong kiểm cold launch; auto-review tạm không thực hiện lệnh ADB vì hết hạn mức, sau thời điểm mở lại đã chạy lại thành công. Không bypass duyệt. MariaDB local đã dừng trong gián đoạn; khởi động đúng XAMPP instance hiện có, không tạo lại datadir hoặc xóa dữ liệu.
