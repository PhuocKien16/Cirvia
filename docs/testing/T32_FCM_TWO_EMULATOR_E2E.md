# T32 — FCM trên hai emulator

Ngày 21/11/2026 (UTC+07). **LIVE_PASS cho bốn nhóm bắt buộc**, gồm chat hai chiều và ACCEPT/REJECT riêng: có card Android và tap đúng đích. [Kết quả từng ca](evidence/t32/live-fcm-status.json), [Firebase responses đã làm sạch](evidence/t32/live-fcm-sends.json). Kết quả lượt đầu trước credentials/device được giữ riêng trong `execution-pre-live.json`.

## Môi trường đã kiểm

- Firebase `cirvia-a8f59`, package `vn.cirvia.cirvia_mobile`. Chủ dự án chỉ định service-account ngoài repo; chỉ đọc đúng file được phép. Google validate-only rồi send cho domain event thật đều được chấp nhận. Không tạo key/đổi IAM, không xuất JSON/raw token/JWT.
- Backend thật ở 8888, emulator dùng `10.0.2.2:8888/api/v1`, gateway Firebase Admin thật. Schema QA mới riêng `cirvia_t32_emulator_20261121_001`, V1–V20; không ghi dữ liệu thử vào DB chính. AI/SMTP/cleanup tắt riêng QA, giữ auth và quyền production.
- Phone/5554 = A; Pixel_10_Pro_XL/5556 = B. Hai AVD Google Play Android 37 x86_64, cùng một APK cài bằng `adb install -r`, không wipe. [Hash A](evidence/t32/live-installed-a.json), [hash B](evidence/t32/live-installed-b.json) đều khớp artifact T32.
- A/B đăng nhập qua UI, opt-in và cấp POST_NOTIFICATIONS thật. SDK tự đăng ký hai token khác nhau: A fingerprint `f9c81e8d6e62`, B `eda06a229b0d`; [registry trước sự kiện](evidence/t32/live-two-registrations.json). A đăng nhập lại: cùng token, generation 1→2.
- Kiểm recipient lần lượt vì hai AVD đồng thời gây thiếu RAM/ANR System UI/Process system. Software GPU, Vulkan off, viewport tạm 720×1600. Không tuyên bố hai máy chạy ổn định đồng thời. B dark/A light được giữ theo thiết lập cũ.
- Source hành động: fixture A/B/Admin gọi HTTP có xác thực vào **domain API thật**. Recipient/Home, permission, card và tap dùng UI native; không dùng ADB tạo notification hay SQL INSERT push.

## Trace transaction → Android → tap

Producer ghi source/inbox/outbox cùng transaction; listener MANDATORY enqueue, worker chỉ đọc commit, tìm token theo recipient/generation/mốc đăng ký, kiểm session/quyền/unread/block, claim rồi gửi ngoài transaction nguồn. Unique event/delivery chống lặp, FCM không rollback nghiệp vụ. [DB QA](evidence/t32/live-qa-database.json).

Tất cả ca dưới: recipient ở Home, permission granted, channel `cirvia_activity` HIGH/importance=4; FCM ACCEPTED, delivery SENT/attempts=1, tag khớp event ID. Preview chung, không có chat body/URL/reason.

| Ca | Source / durable type / recipient | Event | OS card và tap quan sát | Kết quả |
|---|---|---|---|---|
| Friend A→B | FriendRequestService.send → FriendNotificationService.requested; friend inbox + FRIEND B | 1 | [Card](evidence/t32/friendRequest-os.png) → [Lời mời có T32 QA A](evidence/t32/friendRequest-tap.png), request #1 | LIVE_PASS |
| A reaction post B | ReactionService.set/notifyReaction; POST_REACTION author B | 3 | [Card](evidence/t32/postReaction-os.png) → [post #1 của B](evidence/t32/postReaction-tap.png) | LIVE_PASS |
| Chat A→B | ChatService.send → ChatChange.MESSAGE_CREATED; CHAT B | 4 | [Card](evidence/t32/chatAtoB-os.png) → [conversation #1 với A](evidence/t32/chatAtoB-tap.png) | LIVE_PASS |
| Chat B→A | Cùng producer; CHAT A | 12 | [Card A](evidence/t32/chatBtoA-os.png) → [conversation #1 với B](evidence/t32/chatBtoA-tap.png) | LIVE_PASS |
| Admin ACCEPT | AppealService.review: restore + final event + ContentNotificationWriter.appeal; APPEAL_ACCEPTED inbox + CONTENT B | 6 | [Card](evidence/t32/appealAccepted-os.png) → [decision #1/appeal #1 accepted, post #2 PUBLISHED](evidence/t32/appealAccepted-tap.png) | LIVE_PASS |
| Admin REJECT | AppealService.review final event + writer; APPEAL_REJECTED inbox + CONTENT B | 8 | [Card](evidence/t32/appealRejected-os.png) → [decision #3/appeal #2 rejected, post #3 HIDDEN](evidence/t32/appealRejected-tap.png) | LIVE_PASS |

`live-source-*.json` ghi source HTTP, replay và owner results. [Audit](evidence/t32/live-domain-audit.json): A đọc được bài restored, bài rejected 404; A/Admin không resolve event B, A không đọc decision/appeal B. Friend event #1 trả 404 sau request accepted, đúng source policy hiện hành.

## Negative tests và app state

| Kiểm tra | Quan sát |
|---|---|
| Friend pending retry | Duplicate 409; một request-created event cho B |
| Reaction self/retry | B tự reaction không event; A LOVE rồi LOVE lặp chỉ một POST_REACTION #3 |
| Chat replay | Cùng clientMessageId trả 201 rồi 200, một event/message mỗi lần gửi mới |
| Appeal replay | Cùng commandKey 200, một final event/outcome; APPEAL_RECEIVED chỉ in-app |
| Foreground | HIDE #5/#7, Chat #9 accepted khi B foreground, không OS card/local banner; [OS](evidence/t32/live-foreground-chat.json), [UI chat unread=1](evidence/t32/inbox-messages-foreground.png) |
| Inbox separation | [Tất cả](evidence/t32/inbox-all.png) có ACCEPT/REJECT; Tin nhắn riêng; system count=7 không cộng chat unread |
| Cold process | A event #13 LIVE_PASS: PID mất, stopped=false, cùng UID đóng process, [card](evidence/t32/coldStartA-os.png) rồi [restore phiên/tap đúng chat](evidence/t32/coldStartA-tap.png); không force-stop/wipe. Lượt B trước bị gián đoạn, không tính PASS |
| Gateway outage/invalid token/multi-device/logout/switch | H2/MariaDB/Flutter deterministic tests PASS; chưa fault-inject Google live hay switch account native trên hai máy |

Helper QA đầu gọi content page size=100 và nhận 400 **sau ACCEPT đã commit**. Đã dùng size=20 đúng hợp đồng, đọc commandKey của fixture để replay idempotently, không tạo review mới/sửa API. UI dump không idle không được dùng: helper nhận XML ở tên file mới, không đọc lại XML cũ; ảnh native xác minh hiển thị.

## Runbook tái kiểm

1. Khởi động DB/Backend với credentials thật đã cấp, GET push/status. Boolean chỉ là preflight. Dùng account thử được phép/schema riêng; không dùng JWT fixture ở database khác.
2. Cài cùng APK lên hai AVD Google Play, đăng nhập A/B, bật push/cấp quyền. Đối chiếu owner và fingerprint, không xuất raw token. Thiếu RAM thì chạy recipient lần lượt và ghi rõ.
3. Máy nhận Home bằng `adb -s <serial> shell input keyevent KEYCODE_HOME`, không force-stop. Kích hoạt từng domain action qua app/API thật; không đọc nguồn trước worker khi kiểm unread delivery.
4. Đối chiếu event/recipient/delivery và FCM response, mở khay bằng `cmd statusbar expand-notifications`, chụp card, kiểm tag/channel. Tap, đợi REST resolve rồi đối chiếu target/owner/outcome. Chat cả hai chiều; hai appeal trên hai nội dung khác nhau.
5. Kiểm self/retry/IDOR, inbox Tất cả/Tin nhắn, foreground không double banner. Cold test phải chứng minh PID mất và package stopped=false; offline/force-stop không có bảo đảm delivery.
6. Chỉ LIVE_PASS khi thấy card và tap evidence; giữ ca chưa chạy là BLOCKED/SKIPPED. Không bắt đầu T33, không tạo row thử trong DB chính, không build lại nếu artifact chưa đổi.

Full raw logs ở `.guard`; evidence công bố chỉ alias, fingerprint rút gọn và dữ liệu tổng hợp.
