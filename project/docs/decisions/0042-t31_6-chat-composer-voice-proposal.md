# 0042 — T31.6 Chat composer và đề xuất Voice Messages

Ngày: 20/11/2026. **ĐÃ ĐƯỢC OWNER DUYỆT RIÊNG CẢ BACKEND VÀ V16:** “Duyệt Backend 0042-A”; “Duyệt V16, áp dụng sau backup”. Đây là prompt T31.6 Chat/Voice mới, khác task T31.6 comment/reactions tại ADR 0041.

Nguồn: `project/prompts/webadmin/Cirvia_T31_6_Chat_Composer_Voice_Messages_Codex.md` và chỉ dẫn mới nhất: triển khai T31.6 trước, chỉ bắt đầu T31.7 sau khi T31.6 hoàn tất. Ảnh Story Viewer/ô “Trả lời tin...” được giữ làm tham chiếu cho bước sau, không phải phê duyệt API/schema Story.

## Audit trước triển khai AUDIO

| Thành phần | Hiện trạng đã kiểm tra |
|---|---|
| Flutter ChatMessageType / codec | TEXT, IMAGE, VIDEO, SHARED_POST; không AUDIO/VOICE |
| ChatMessage / ChatAttachment entities | Type là String; attachment có sẵn durationMs/audioCodec, dimensions nullable ở entity |
| ChatInput.send | Từ chối type ngoài TEXT/IMAGE/VIDEO/SHARED_POST |
| ChatMediaInspector | Chỉ IMAGE JPEG/PNG/WebP và VIDEO MP4 H.264 có/không AAC; audio-only bị từ chối |
| ChatMediaService | Reserve → binary PUT/SHA-256 → kiểm nội dung → READY → ATTACHED; staging TTL 24h, lease 5 phút, tối đa 10 upload chưa gửi |
| AttachmentDto / Flutter ChatAttachment | Width/height hiện là số nguyên bắt buộc; chưa mô tả audio không có dimensions |
| V14 | Ba CHECK không cho AUDIO: chk_chat_media_type, chk_chat_ready_metadata, chk_chat_message_shape; width/height bắt buộc khi READY |
| Private media | PrivateChatStorage nằm ngoài public uploads; JWT/membership mỗi GET/HEAD/Range; không public URL |
| Realtime/unread/notifications | REST persist + AFTER_COMMIT MESSAGE_CREATED/CONVERSATION_UPDATED/MESSAGE_READ; unread từ DB; tab Tin nhắn dùng Chat inbox, không có bảng Chat notification riêng cần tạo |
| Flutter native | Chưa có recorder dependency hoặc RECORD_AUDIO trong AndroidManifest; đã có video_player cho phát media |

Đã kiểm Entity, DTO, Repository, Service, Controller, ChatInput, media inspector/storage, WebSocket, contract Chat và migration V14/V15. Tên `audioCodec` đang phục vụ track AAC bên trong VIDEO; **không chứng minh voice message đã được hỗ trợ**. Không gửi file âm thanh giả type VIDEO, không dùng SHARED_POST thay AUDIO, không dựng URL/API hoặc số duration/waveform giả.

## Phần đã được giao và triển khai độc lập

Composer dùng theme Cirvia: ảnh/video và micro cạnh nhau bên trái, emoji trong InputDecoration.suffixIcon bên phải ô nhập, Send bên ngoài bên phải. Micro vẫn hiện khi nhập chữ. Sau phê duyệt, micro được nối với recorder thật qua controller được inject; hỏi quyền tại thời điểm bắt đầu, stop/cancel/preview và xác nhận gửi. Các composition không được inject voice controller vẫn disabled, không có action ghi/gửi giả.

Giữ gallery menu, emoji picker/caret/selection, media queue/caption, text bubble và custom cards. Send bị khóa khi text trống/whitespace hoặc quá 2.000 Unicode code points (media đã chọn vẫn gửi được không cần caption như trước), khi mất quyền hoặc đang submit. Khóa submit ngăn nhấn trùng; text đang soạn tiếp không bị phản hồi gửi trước ghi đè. Phần composer ban đầu chỉ sửa presentation; phần AUDIO sau phê duyệt bổ sung đúng các integration/domain/data/manifest được mô tả dưới đây, không đổi package/lockfile.

## 0042-A — Backend AUDIO đã duyệt

**APPROVED.** Owner xác nhận “Duyệt Backend 0042-A”. Hợp đồng active được cập nhật ở [chat.openapi.json](../../contracts/chat.openapi.json); [bản review](../../contracts/proposed/t31_6-chat-voice.md) giữ lịch sử quyết định. Không thêm URL upload hoặc kênh WebSocket mới; mở rộng REST/DTO hiện có.

- Type `AUDIO` cho upload/attachment/message. Voice-only, `body=null`, `sharedPostId=null`, attachment thuộc chính sender/conversation, chỉ attach một lần.
- M4A/MP4 audio-only, MIME `audio/mp4`, đúng một stream AAC-LC; không video/cover-art/subtitle/data/external reference. Thời lượng 1–120.000 ms, tối đa 10 MiB. Đây là giới hạn đã được duyệt và triển khai.
- Client ghi âm trong giới hạn đó; server tự probe và decode để xác nhận codec/duration/bytes. Kiểm cả thời lượng decoded qua FFmpeg progress, không chỉ container metadata; decode bị chặn ở 121 giây và reject nếu vượt 120 giây. Không tin duration từ client hoặc extension tệp. Dùng FFprobe/FFmpeg và giới hạn process/slot/timeout hiện có; thiếu công cụ trả 503.
- Attachment AUDIO trả duration thật; width/height/rotation null, không bịa dimensions. Đổi Java DTO từ int sang Integer và Flutter model thành nullable riêng cho audio; ảnh/video vẫn dimensions dương và JSON cũ giữ nguyên giá trị.
- Storage/lease/SHA-256/expiry staging/claim/idempotency, auth Friends/Block/ACTIVE và read history giữ chính sách T27. Staged chỉ uploader; recipient chỉ được đọc sau message commit. GET/HEAD/Range xác thực mỗi request, private/no-store/nosniff. Không đổi sang Cloudinary/public uploads.
- REST send vẫn idempotent theo clientMessageId; replay upload theo clientUploadId + checksum. Retry không tạo message/unread/event trùng. WebSocket chỉ phát MessageDto/ConversationDto sau commit; không bytes/token/storage key/URL có credential. Preview Chat: “Đã gửi một tin nhắn thoại”. Không tạo bảng thông báo mới hoặc ghi audio vào friend_notifications.
- Không đổi nghĩa TEXT/IMAGE/VIDEO/SHARED_POST, giữ các route/request cũ. Flutter codec phải hiểu AUDIO trước khi mở gửi loại mới; client cũ hiện reject unknown type nên cần cập nhật đồng bộ, không tuyên bố các binary cũ tự đọc được AUDIO.

File dự kiến sau duyệt: ChatInput/ChatMediaInspector, ChatDtos/ChatService/ChatController (MIME/extension), contract Chat/WS; codec/model/repository/controller/player/recorder Flutter và Android RECORD_AUDIO. Không thay stack, Web Admin hoặc hệ thống media khác.

## 0042-B — Flyway V16 đã được duyệt riêng, áp dụng sau backup

**APPROVED SEPARATELY:** owner xác nhận “Duyệt V16, áp dụng sau backup”. Đã kiểm V15 là migration cuối trước khi cấp V16. Hai bản SQL nằm trong `db/vendor/mariadb/V16__chat_audio_messages.sql` và `db/vendor/mysql/V16__chat_audio_messages.sql`, theo cơ chế vendor locations hiện có của V6. Không sửa cấu hình Flyway hoặc migration cũ. Kết quả backup/restore/validate/apply và preservation ở báo cáo task.

Chỉ thay ba CHECK trên hai bảng hiện có, không thêm/xóa bảng, cột hoặc dữ liệu:

1. `chat_attachments.chk_chat_media_type`: cho IMAGE/VIDEO/AUDIO.
2. `chat_attachments.chk_chat_ready_metadata`: giữ điều kiện chung READY/ATTACHED về storage/MIME/size/checksum và hai nhánh ảnh/video nguyên nghĩa; dimensions dương chỉ bắt buộc cho ảnh/video. Nhánh AUDIO yêu cầu `audio/mp4`, duration 1–120.000 ms, bytes ≤10.485.760, audio_codec=aac, video_codec/width/height/rotation null. Các CHECK dimensions/duration hiện có tiếp tục áp dụng.
3. `chat_messages.chk_chat_message_shape`: giữ ba nhánh cũ; thêm AUDIO với attachment không null, body/shared_post_id null. FK `(attachment_id, conversation_id, sender_id, message_type)` và các UNIQUE hiện có không đổi.

Không sửa migration V14/V15 đã áp dụng, không tắt CHECK/FK. Giới hạn track/profile/channels phải kiểm bằng media inspector vì DB chưa lưu các thuộc tính đó; không thêm cột chỉ để lặp metadata probe.

Sau duyệt V16: xác minh MySQL/MariaDB thực tế và cú pháp thay constraint; backup database trước apply, xác minh backup đọc được; thử trên schema validation riêng, so số hàng và dữ liệu/constraint trước–sau, chạy Flyway validate + test idempotency/invalid shapes/FK trước khi áp dụng database đích theo phạm vi được duyệt. MySQL DDL có implicit commit: kế hoạch phục hồi phải dựa vào backup, không hứa transactional rollback.

Phê duyệt 0042-A **không tự phê duyệt** 0042-B; phê duyệt V15 hoặc 0041 trước đây không áp dụng cho thay đổi này. Phê duyệt Backend/migration cũng không cấp phép Android build/run/clean.

## Flutter voice được triển khai sau phê duyệt

Adapter recorder được inject qua controller/repository/service, không HTTP/native recorder trong widget. Chỉ hỏi quyền microphone khi nhấn micro bắt đầu ghi; hỗ trợ deny/permanent deny, stop/cancel, elapsed time, auto-stop ở giới hạn, file tạm và cleanup. Không waveform nếu thiết bị không cung cấp amplitude thật. Giữ draft text khi mở/đóng recording; không auto-send.

Preview có play/pause/progress/duration thật, hủy/ghi lại và xác nhận Gửi riêng. Tái sử dụng video_player hiện có ở chế độ texture (đã đối chiếu mã ExoPlayer Android được cài, hỗ trợ kích thước 0 khi không có video); không thêm dependency. Recorder qua MethodChannel và Android MediaRecorder AAC/MPEG-4, mono/44.1 kHz/96 kbit/s; RECORD_AUDIO chỉ được hỏi khi nhấn ghi. Native stop ở 119 giây để có headroom AAC padding dưới giới hạn server 120 giây. File ở private cache, delete chỉ chấp nhận canonical path trong thư mục/owner tương ứng. Không background service, waveform giả hoặc public audio URL. Tham chiếu kỹ thuật: [MediaRecorder](https://developer.android.com/reference/android/media/MediaRecorder), [runtime permissions](https://developer.android.com/training/permissions/requesting).

Background/route leave/session change dừng ghi/phát; lỗi/race loại phản hồi muộn và xóa file đúng owner. Audio card riêng không có text bubble xanh bao ngoài. Preview và tin gửi dùng cùng audio controls; play/seek/progress theo player thật, revalidate private metadata trước play, chỉ một audio phát trong conversation, session end dispose player. Upload/send/retry dùng draft UUID/uploadId cũ và reconcile event đã commit. Không biến cancel trong lúc upload thành gửi thành công.

## Test sau duyệt và trạng thái bước kế tiếp

Backend: reserve/upload/send/history/GET/HEAD/Range; bytes/MIME/codec/duration/size sai; công cụ vắng; hai users realtime/read/unread; người thứ ba/guest không đọc; block/non-friend/inactive không gửi; staged peer không đọc; replay/idempotency không lặp; lỗi/cleanup/restart không mất media đã attach; regression ảnh/video/SHARED_POST; ba CHECK và FK trên DB thật.

Flutter: permission deny/permanent deny, stop/cancel/max duration, preview/send/retry, stale session, cleanup, background/foreground, progress thật, hai tài khoản receive/play/pause/restart, private media failure; focused test/analyze và manual QA Android sau khi có phép chạy. Không tự build/run/clean.

Trạng thái nghiệm thu mới nhất và giới hạn Android native chưa được phép chạy nằm tại [báo cáo T31.6 Chat/Voice](../reports/t31_6-chat-composer-voice.md). Sau khi T31.6 được hoàn thiện mới làm S1 audit/proposal Stories và xin duyệt API/schema Story riêng. Phê duyệt 0042 không tự cấp quyền Backend/Flyway cho T31.7. Không chuyển T32.
