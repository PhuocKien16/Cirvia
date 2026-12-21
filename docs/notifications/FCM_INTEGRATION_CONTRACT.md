# T31.10 — Hợp đồng FCM Cirvia

> Cập nhật T32 ngày 21/11/2026: xem [ADR 0047](../../project/docs/decisions/0047-t32-push-reliability-and-client-disconnect.md). Flutter mặc định thử Firebase khi có config, vẫn hỗ trợ `FCM_ENABLED=false` và không chạy trong mock mode. Thiết bị chưa chọn được hỏi opt-in sau đăng nhập; opt-out cũ được giữ. Channel Android là `cirvia_activity`, PRIVATE/HIGH, gửi notification+data với tag theo event; foreground chỉ refresh in-app. Heartbeat cùng identity không dời `registered_at`; timestamps SQL được truncate microsecond. Không có thay đổi public API/schema. Trạng thái live mới nhất nằm trong [báo cáo T32](../testing/T32_RELEASE_READINESS.md), các kết quả T31.10 bên dưới là lịch sử.

Nguồn kiểm tra: Flutter/Spring Boot/Entity/Repository/REST/WebSocket thực tế, 21/11/2026; sau T31.9 và V19. Quyền triển khai/schema bổ sung nằm trong prompt AUTO, quyết định kỹ thuật tại `project/docs/decisions/0046-t31_10-fcm.md`.

## Hiện trạng và ranh giới

- Application ID/namespace Android: `vn.cirvia.cirvia_mobile`. Verification 21/11 xác nhận có cả Groovy và Kotlin: Flutter SDK ưu tiên `settings.gradle`/`app/build.gradle` (AGP **8.11.1**, Kotlin **2.3.10**, wrapper **8.14.3**, Java 17); bản `.kts` chứa AGP 9.1.0/Kotlin 2.4.0. Đã bổ sung Google Services 4.4.4 vào bộ Groovy đang được ưu tiên, không đổi phiên bản Android/Kotlin. Variant benchmark có suffix `.benchmark` nên cần cấu hình Firebase app riêng nếu chủ dự án dùng variant đó.
- Trước task: không có Firebase, token registry hay FCM adapter. Chat đã có `ChatChange.MESSAGE_CREATED` và durable messages; Friends có `friend_notifications`; T31.9 có `content_notifications` và `ContentNotificationWriter.Created`. Comment/reaction chưa có inbox bền vững.
- Không thay Firebase Auth/Firestore/Storage vào Cirvia. JWT/session, MySQL, REST, WebSocket và unread hiện có giữ vai trò quyết định quyền/dữ liệu. Không có FCM Web Admin.
- Phụ thuộc được resolve thật: FlutterFire core 5.2.0, messaging 17.1.0; Firebase Admin Java 9.12.0 (loại Firestore/Cloud Storage). Dart SDK cài đặt 3.13.7. T32 đã build đúng một APK Debug, cài cùng artifact lên hai AVD, không clean hoặc nâng dependencies.
- T32 đã kiểm `google-services.json` local: project `cirvia-a8f59`, package khớp. Backend local bật FCM, project ID và credentials ngoài repo do chủ dự án chỉ định đã hợp lệ; gửi Google FCM và nhận Android thật cho đủ bốn nhóm, gồm chat hai chiều/ACCEPT/REJECT. [Bằng chứng](../testing/T32_FCM_TWO_EMULATOR_E2E.md). Flutter mặc định thử Firebase khi có config (`FCM_ENABLED=false` tắt rõ ràng, mock mode bỏ qua); server vẫn mặc định false khi chưa cấu hình. Cấu hình thiếu/lỗi không làm hỏng Chat.

## Nguồn sự kiện và transaction

```mermaid
flowchart LR
  A[REST action và kiểm quyền] --> B[(Nguồn và inbox MySQL)]
  B --> C[(push_events cùng transaction)]
  C --> D[Worker chỉ đọc sau commit]
  D --> E[Kiểm session, recipient, nguồn, block, unread]
  E --> F[Firebase gateway]
  F --> G[Android notification chung]
  G --> H[Tap: REST kiểm quyền lại rồi mở màn hiện có]
```

| Nguồn thực tế | Event | Route sau kiểm quyền | Nội dung preview |
|---|---|---|---|
| Chat text/image/video/AUDIO/SHARED_POST | CHAT từ MESSAGE_CREATED | Cuộc trò chuyện hiện có | Bạn có tin nhắn mới |
| STORY_REPLY | CHAT cùng luồng Chat | Cuộc trò chuyện; Story Card kiểm quyền/hạn 24h như cũ | Bạn có tin nhắn mới |
| Friend request/accepted đã lưu inbox | FRIEND | Thông báo hiện có | Cập nhật kết bạn chung |
| Admin hide/restore/chờ xóa/hủy/xóa mềm và ACCEPT/REJECT appeal | CONTENT | Quyết định của chính chủ | Cập nhật nội dung và khiếu nại chung |
| Bình luận/trả lời mới | COMMENT | Post Detail, mở phần bình luận | Bình luận mới chung |
| Post/comment reaction | POST_REACTION/COMMENT_REACTION | Post Detail/bình luận | Cảm xúc mới chung |

Không tạo push từ AI flagged, tạo bài viết hoặc tự gửi receipt khi chính người dùng nộp appeal (`APPEAL_RECEIVED` vẫn ở inbox T31.9). Không có durable account-enforcement event hiện tại; task này không tự thêm xử phạt tài khoản. Story Reply không gửi media URL hay mở trực tiếp một Story đã hết hạn.

Producer ghi metadata trong transaction nguồn. Reaction chỉ phát event khi type thực sự đổi; PUT/legacy LIKE không đổi trạng thái không sinh thông báo mới. Worker đọc committed rows, claim bằng compare-and-set và lease; Firebase được gọi ngoài transaction nguồn. Unique event hash chống lặp khi retry REST; mỗi event/token-generation có một delivery. Hai worker không cùng claim một delivery. Không giữ body Chat trong event/delivery; adapter Chat chỉ truy vấn sender/sequence và membership, không đọc text/media payload.

Tối đa 20 event và 20 delivery mỗi tick; 5 lượt xử lý delivery, backoff 30/60/120/240/480 giây và lease 180 giây. SDK có cơ chế retry nội bộ riêng; 5 lượt không có nghĩa đúng 5 HTTP request. Event quá 24 giờ không được phát push. Gateway UNREGISTERED chỉ vô hiệu token-generation tương ứng; lỗi tạm thời không rollback Chat/Post. Gateway chưa cấu hình không gọi mạng và không tiêu hao attempt.

FCM không bảo đảm exactly-once sau timeout hoặc tiến trình dừng. Retry giữ eventId và Android tag để thay card cùng event; collapse key dùng ba nhóm Chat/Content/Social. Lịch sử và counter vẫn lấy REST, kể cả khi OS gộp/bỏ một số push.

## V20 và vòng đời token

Chỉ thêm `push_device_tokens`, `push_events`, `push_deliveries`; không sửa bảng cũ, không backfill. `push_events` chứa metadata sự kiện của inbox cũ; chỉ COMMENT/REACTION được chiếu thành inbox activity mới. Không tạo inbox Chat/Friends/Moderation thứ hai.

- Installation UUID được lưu local; token chỉ ở bộ nhớ/SDK và gửi trong HTTPS/REST body, không SharedPreferences, URL, log, báo cáo hoặc response.
- Server lấy user và sessionHash từ JWT đã xác minh. Token/installation duy nhất; refresh, đổi tài khoản hoặc bật lại tăng generation khi identity thay đổi. Một user có nhiều installation.
- Logout thu hồi đúng session; revoke-all/password reset thu hồi session liên quan. Worker kiểm session/account trước gửi. DELETE từ user/phiên cũ không vô hiệu token đã đăng ký cho user/phiên mới.
- Android permission và opt-in thiết bị cùng phải được bật. Thiết bị chưa từng chọn được giải thích và hỏi sau đăng nhập; lựa chọn tắt trước đó được giữ. Cài đặt → Thông báo đẩy cho phép đổi lựa chọn. Denied không lấy/đăng ký token và switch không báo đang bật. Khi resume/token refresh, đồng bộ lại.
- Opt-out thu hồi Backend và SDK. Nếu mất mạng, trạng thái nói rõ chưa xác nhận thu hồi; không báo thành công giả. Một push đã được FCM chấp nhận trước logout/block không thể thu hồi chắc chắn; preview chung và kiểm lại recipient khi tap ngăn lộ nội dung.
- Raw registration token được lưu trong DB phục vụ gửi, chỉ có write API cho client; cần bảo vệ DB/backup như dữ liệu nhạy cảm. Không có endpoint liệt kê token.

## REST thực tế

Prefix `/api/v1`; tất cả yêu cầu phiên ACTIVE và phản hồi private/no-store. Hợp đồng máy đọc tại `project/contracts/push.openapi.json`.

| Method/path | Contract |
|---|---|
| GET `/push/status` | `{schemaReady, deliveryConfigured}`; không trả secret/token |
| PUT `/push/devices/{installation}` | `{token}`; UUID, token 20–4096 ký tự; từ chối userId/trường lạ; 204 |
| DELETE `/push/devices/{installation}` | Thu hồi đúng owner + session; idempotent 204 |
| GET `/push/events/{id}` | Recipient + quyền hiện tại; `{kind,referenceId,postId,commentId}` hoặc 404 |
| GET `/notifications/activity?page=0&size=20` | Spring-shaped page; size 1–50; lọc quyền trước count/paging |
| GET `/notifications/activity/unread-count` | `{unreadCount}` từ MySQL |
| POST `/notifications/activity/{id}/read` | Recipient/visibility hiện tại; idempotent 204 |

Payload FCM chỉ có notification title/body chung và data `{v:"1",eventId,kind,recipientId}` (các ID là chuỗi). Không email, tên người gửi, text Chat, media URL, lý do kiểm duyệt, JWT hay secret. Không tin route/ID tùy ý từ push: Flutter gọi resolve, và Post được tải lại từ repository trước điều hướng. Comment mở phần bình luận của bài gốc; chưa thêm scroll/highlight riêng tới một comment.

## Flutter và counter

Foreground chỉ refresh các controller/inbox hiện có; không tạo local OS card, tránh duplicate với FCM. Background/terminated bình thường dùng notification payload của Android; background handler không đọc media, gọi REST hoặc tạo card thứ hai. Cold tap đợi phiên đúng recipient, khởi tạo Navigator, rồi kiểm quyền Backend; phiên sai bị bỏ. Nguồn ẩn/xóa/không có quyền hiển thị thông báo khôi phục bằng tiếng Việt.

Bell hệ thống = Friends + Content T31.9 + Activity, chỉ cộng số Backend đã xác nhận. Chat unread vẫn ở Chat controller/watermark riêng. Không tăng counter theo số FCM nhận được. Tab Tất cả gồm inbox hệ thống; tab Tin nhắn dùng danh sách Chat cũ. Mark-read theo API inbox và hành vi đọc Chat hiện có; tap push không tự suy đoán counter.

## Thiết lập cần chủ dự án thực hiện

1. Trong dự án Firebase do chủ dự án quản lý, đăng ký Android app đúng `vn.cirvia.cirvia_mobile`, cấp `google-services.json` tại `mobile/android/app/`. File được ignore. Không dùng service-account JSON trong Flutter.
2. Cấp service-account JSON có quyền gửi FCM thích hợp, lưu **ngoài repository**, đặt `GOOGLE_APPLICATION_CREDENTIALS` đến file thật, `CIRVIA_FCM_PROJECT_ID` đúng project và `CIRVIA_FCM_ENABLED=true` cho process Backend. Gateway hiện đọc file bằng `GoogleCredentials.fromStream()`, không tự tìm ADC bằng `getApplicationDefault()`; chỉ chạy `gcloud auth application-default login` chưa đủ. Không tự cấp Editor/Owner hay gửi key qua log/chat.
3. T32 đã được phê duyệt và build đúng một APK Debug với `FCM_ENABLED=true`, DATA_MODE=api và API `http://10.0.2.2:8888/api/v1`; không clean. Bản hiện tại cũng thử Firebase mặc định nếu không truyền flag. Artifact/hash/bằng chứng ở báo cáo T32; cài cùng artifact trên hai emulator online. Backend 10.0.2.2 là REST, không phải endpoint Firebase.
4. Thiết bị/emulator phải có Google Play services phù hợp; Android 13+ cần permission thông báo. Đăng nhập, mở Cài đặt → Thông báo đẩy và bật; kiểm GET push/status và trạng thái đăng ký, không in token.
5. Re-check `adb devices` trước manual test, không suy luận từ cấu hình AVD. T32 đã chạy hai AVD hiện có và kiểm nhận lần lượt vì RAM/ANR khi chạy đồng thời; không reinstall/wipe emulator.

Không thể cam kết nhận ngay khi offline, Doze/battery restrictions hoặc force-stop. Cần mở ứng dụng trở lại sau force-stop. T32 đã xác nhận packaging, native Home delivery/tap trên cả hai AVD và cold process/tap trên A; các state/device khác giữ giới hạn theo báo cáo, không suy rộng thành bảo đảm delivery.

Hướng dẫn từng bước và ma trận hai emulator: [FCM_SETUP_AND_LIVE_VERIFICATION.md](FCM_SETUP_AND_LIVE_VERIFICATION.md). Kết quả kiểm lại, bao gồm cấu hình thiếu, APK cũ và test thực tế: [T31_10_FCM_VERIFICATION_REPORT.md](../testing/T31_10_FCM_VERIFICATION_REPORT.md).

Nguồn nền tảng chính thức: [FCM Flutter setup](https://firebase.google.com/docs/cloud-messaging/flutter/get-started), [nhận và mở thông báo](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages), [quản lý token](https://firebase.google.com/docs/cloud-messaging/manage-tokens), [Firebase Admin setup](https://firebase.google.com/docs/admin/setup), [Admin Java release notes](https://firebase.google.com/support/release-notes/admin/java). SDK mới vẫn hỗ trợ token API đã dùng nhưng đánh dấu deprecated (`getToken/onTokenRefresh/deleteToken`, Java `setToken`); FID/register là hợp đồng khác, chưa tự chuyển schema/token hiện tại sang FID.
