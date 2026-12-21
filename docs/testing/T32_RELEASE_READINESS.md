# T32 — Kết quả bàn giao

Ngày 21/11/2026 (UTC+07). **T32 DONE cho phạm vi sửa lỗi và nghiệm thu bắt buộc của prompt chuẩn** `Cirvia_T32_AUTO_FULL_QA_FCM_4_EVENTS_APK_FIX_FINAL.md`. Bốn nhóm FCM đã nhận trên Android thật; chat hai chiều và ACCEPT/REJECT là các ca riêng. Các giới hạn QA mở rộng vẫn được ghi bên dưới, không coi skip là PASS. Không bắt đầu T33, không release/publish.

## Kết quả bắt buộc

| Ca | Kết quả | Bằng chứng Android |
|---|---|---|
| Friend request A→B | LIVE_PASS, event #1 | [Card](evidence/t32/friendRequest-os.png), [tap lời mời A](evidence/t32/friendRequest-tap.png) |
| Reaction A→post B | LIVE_PASS, event #3; self/retry không thêm event | [Card](evidence/t32/postReaction-os.png), [tap post #1](evidence/t32/postReaction-tap.png) |
| Chat A→B | LIVE_PASS, event #4; preview không lộ tin nhắn | [Card](evidence/t32/chatAtoB-os.png), [tap conversation #1](evidence/t32/chatAtoB-tap.png) |
| Chat B→A | LIVE_PASS, event #12 | [Card A](evidence/t32/chatBtoA-os.png), [tap conversation với B](evidence/t32/chatBtoA-tap.png) |
| Admin ACCEPT appeal B | LIVE_PASS, event #6; post #2 restored/PUBLISHED | [Card](evidence/t32/appealAccepted-os.png), [outcome/decision đúng](evidence/t32/appealAccepted-tap.png) |
| Admin REJECT appeal B | LIVE_PASS, event #8; post #3 HIDDEN | [Card](evidence/t32/appealRejected-os.png), [outcome/decision đúng](evidence/t32/appealRejected-tap.png) |
| Foreground/inbox | LIVE_PASS trong ca đã đo: không double banner; chat/system counts riêng | [Foreground OS](evidence/t32/live-foreground-chat.json), [Tất cả có hai outcome](evidence/t32/inbox-all.png), [Tin nhắn riêng](evidence/t32/inbox-messages-foreground.png) |
| Cold process/tap | LIVE_PASS trên A, event #13; process bị đóng cùng UID, stopped=false, không force-stop; tự restore phiên rồi đúng chat | [Process evidence](evidence/t32/live-background-termination-a.json), [card](evidence/t32/coldStartA-os.png), [tap cuối](evidence/t32/coldStartA-tap.png) |
| Incident A client abort | LIVE_NETWORK_PASS trên host: TCP reset khi tải media, request sau vẫn 200/206; narrow resolver tests PASS | [HTTP/TCP evidence](evidence/t32/live-client-abort.json); chưa cancel bằng UI Android |
| Incident B packageDebug | PASS, đúng một build Debug 90,4s, stacktrace/info; cùng artifact cài cả hai AVD, hash cài khớp | [Build](evidence/t32/apk-build.json), [A](evidence/t32/live-installed-a.json), [B](evidence/t32/live-installed-b.json) |

Hai token SDK thật khác nhau, quyền Android granted, channel HIGH; FCM accepted, delivery SENT, OS tag và tap được đối chiếu độc lập. Source do A/B/Admin gọi REST có xác thực trong database tổng hợp riêng; recipient/tap qua UI native. Các AVD nhận được kiểm lần lượt do RAM/ANR khi mở đồng thời. Chi tiết transaction/token/recipient/source: [runbook và matrix](T32_FCM_TWO_EMULATOR_E2E.md), [JSON kết quả](evidence/t32/live-fcm-status.json), [send responses](evidence/t32/live-fcm-sends.json).

## Kiểm thử đã chạy

| Phần | Kết quả và giới hạn chính xác |
|---|---|
| Backend full | 448 tổng: 430 thực thi PASS, 18 skip; trước bản UTC wire-time cuối |
| Backend focused | 41/41 trước wire-time cuối; source push cuối 31/31 H2 và 31/31 MariaDB fixture, gateway MOCKED |
| Native audio/video trên host | FFmpeg + HTTP/WebSocket: 7 PASS, 1 SQL-only skip; không thay kiểm Android playback |
| Flutter | 751 PASS, 1 live Story skip; 16 FCM mock nằm trong tổng này |
| Analyze | 0 error, 0 warning, 8 info; exit=1, không báo analyze sạch |
| Web Admin | 119/119; Vue typecheck/Vite build PASS, warning chunk >500 kB |
| Live continuation | 6/6 ca FCM bắt buộc + cold launch A; foreground/separation và owner IDOR/restore HTTP thật; không sửa thêm production source/build lần hai |
| Bảo toàn | DB chính read-only trước/sau vẫn V20: 0 token, 3 event, 0 delivery; không migration lại/xóa dữ liệu chính |

Lịch sử lỗi và skip được giữ trong [test cases](T32_TEST_CASES.md) và `execution-pre-live.json`; các lượt mock cũ không được đổi hồi tố thành live. Lượt đầu helper QA page size=100 bị 400 sau ACCEPT commit; đã dùng size=20 và replay cùng commandKey, không nhân đôi quyết định. UI dumps thất bại không dùng thay bằng chứng ảnh.

## APK và vận hành local

[Debug APK](../../mobile/build/app/outputs/flutter-apk/app-debug.apk): 167312547 bytes, SHA-256 `e7e100227bb9c2c624a845632a23028a6669329a6c960479b0faa8ca0a72d33d`. ZIP hợp lệ, chứa opt-in/status Dart, Firebase native/channel. Build target x64 nhưng artifact thực tế còn arm64-v8a/armeabi-v7a/x86_64; không gọi là APK chỉ x64. Flags DATA_MODE=api, FCM_ENABLED=true, REST `10.0.2.2:8888/api/v1`.

Credential blocker đã được giải quyết bằng đúng file chủ dự án cho phép, nằm ngoài repo. Local Backend project ID/path đã khớp; không cần cung cấp key lại. Dữ liệu fixture ở schema `cirvia_t32_emulator_20261121_001`, giữ để đối chiếu, không gộp vào DB chính. Phiên QA chỉ dùng với Backend QA; khi mở Backend dev thường, đăng nhập lại tài khoản dev để SDK đăng ký vào DB tương ứng.

Cuối lượt: viewport QA trả về mặc định, dừng emulator/Backend QA do agent khởi chạy để trả cổng 8888; MariaDB XAMPP hiện có được giữ chạy. Không khởi động Backend chính với seed/migration ngoài phạm vi. Không xóa fixture hay dữ liệu ứng dụng.

## Giới hạn và quyết định tiếp theo

- **Không còn P1 FCM chưa nghiệm thu trong bốn nhóm được giao.** Lượt cold test B bị mất emulator, không tính PASS; cold process/tap đã được xác minh độc lập trên A. Hai AVD đồng thời chưa ổn định trên máy hiện tại.
- MySQL 8/vendor restart, fault injection Google live, native logout/switch/multi-device, denied/offline và full voice/video/Story/manual UI chưa nghiệm thu lại; automated/host results nêu trên vẫn giữ đúng phạm vi. Muốn kiểm thêm cần máy đủ RAM và môi trường fixture tương ứng; không bật thử trên dữ liệu người dùng thật.
- AI live provider/độ chính xác tiếng Việt không được đánh giá lại; giữ observe-only, Risk Score tắt và retention/soft delete hiện hành. Không permanent purge hoặc đổi policy/ngưỡng.
- Analyze còn 8 info và bundle-size warning; không đổi rule/snapshot để vượt kiểm tra. Không chứng nhận bảo mật/phát hành toàn hệ thống.

**GO để review/chốt kế hoạch T33 sau khi chủ dự án xem kết quả; không tự bắt đầu T33. NO-GO cho phát hành production chỉ dựa trên lượt QA này.** Các ca mở rộng chưa chạy được giữ là giới hạn QA, không che bằng LIVE_PASS.

File thay đổi: [manifest](T32_CHANGED_FILES.json), [root cause](T32_ROOT_CAUSE_AND_FIXES.md), [security](T32_SECURITY_AUDIT.md), [ADR 0047](../../project/docs/decisions/0047-t32-push-reliability-and-client-disconnect.md). Giữ working tree có sẵn; không commit/push, không clean/cache purge.
