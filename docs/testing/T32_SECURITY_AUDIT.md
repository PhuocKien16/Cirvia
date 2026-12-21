# T32 — Kiểm tra quyền, riêng tư và độ tin cậy

Ngày 21/11/2026. Đây là phạm vi kiểm thử cụ thể, không phải chứng nhận an ninh toàn hệ thống. Nguồn kết quả: các suite T32, không dùng kết quả PRE-T32 thay test của lượt này.

| Ranh giới | Kiểm chứng thực tế | Kết quả / giới hạn |
|---|---|---|
| JWT, session, USER/ADMIN | Full Backend: account-session, auth, registration, password-recovery; quyền ở HTTP/service | PASS ca thực thi; migration-vendor/restart cần env riêng vẫn skip |
| Token owner/session | Push REST kiểm JWT, từ chối userId injection, multi-device, switch/revoke/generation, status không trả token | TESTED_MOCK PASS; lượt tiếp tục có hai registration SDK thật A/B, fingerprint khác nhau, A đăng nhập lại tăng generation |
| Recipient IDOR | Resolve event người khác 404; appeal event không cho Admin/peer; post/chat recipient-only | TESTED_MOCK PASS, không lấy role từ client |
| Chat/media/WebSocket | Full Chat REST/WebSocket: membership, outsider/admin không được đọc private chat tùy ý, block, dedup/unread/metadata; follow-up FFmpeg audio/video + HTTP/WebSocket | PASS ca đã chạy; follow-up 7 PASS/1 SQL skip, không tuyên bố Android playback |
| Story | Expiry, block/unfriend/inactive, seen, reply idempotence, private source | PASS H2 ca thực thi; DB-only V17/native method có early-return nếu thiếu fixture |
| Media traversal/hidden source | EnforcementMediaAccess: unknown/traversal 4xx, GET/HEAD/Range/conditional không bypass hidden, authorized owner/admin theo loại content | PASS; không mở rộng quyền Admin sang private Chat |
| Report deleted snippet | AdminReportReview thêm assertion top text + nested snippet đều null cho deleted/parent-deleted | PASS 10/10 suite, source mask đã có trước T32 |
| Moderation/appeal | Observe-only AI, Admin action, accepted restore trong transaction, rejected hidden, inbox persisted, replay/rollback | PASS fixture; chưa review dữ liệu người dùng thật để tạo push thử |
| Retry và lỗi provider | Push 5 attempts/lease, UNREGISTERED đúng generation, FCM exception không rollback tin; mock AI provider failures trong full suite | TESTED_MOCK PASS; không fault-inject cloud live |
| Logout/badge | Cache fixture A→B và controller count đợi đủ inbox; Chat/system counter riêng | Flutter PASS sau sửa race, chưa kiểm badge native tray |
| Lock-screen preview | SDK payload chỉ v/eventId/kind/recipientId và thông báo chung, PRIVATE; không body Chat, media URL hay reason | Payload test PASS; card Android thật đã thấy preview chung cho bốn loại, chat hai chiều; không kiểm thiết bị có khóa màn hình |
| Client abort | Resolver chỉ nhận transport disconnect; async cần nguyên nhân được nhận diện; generic IO vẫn được báo lỗi | Converter tests và TCP reset thật PASS; request sau vẫn 200/206; chưa cancel từ UI emulator |
| Secret hygiene | Google config và `.env.local` được git-ignore, không tracked; source không thêm secret, token DTO redacted | PASS cho thay đổi T32; không khẳng định đã kiểm mọi secret lịch sử |

## Bản sửa có tác động bảo vệ dữ liệu

`registered_at` không dời theo heartbeat và vẫn đổi khi ownership/generation đổi. Wire time cần giữ microsecond: trên MariaDB + Connector/J hiện cài, Timestamp parameter mất phần lẻ; đã chuyển riêng push metadata sang UTC text chính xác và đọc cùng UTC calendar. Không nới rule để backfill token mới; regression kiểm cả SQL fixture.

Log registration chỉ sau commit, gồm user ID và 12 ký tự fingerprint SHA-256. Log send/delivery chỉ event/kind/attempt/enum; không in token, credential path/key, provider exception body, message hoặc media URL. Không thêm endpoint đọc token, không cấp IAM, không đổi quyền tài khoản.

## Rủi ro và việc chưa xác minh

- **Bốn nhóm FCM đã LIVE_PASS**: 6 ca độc lập, gồm chat hai chiều và ACCEPT/REJECT; có Firebase accepted, Android card và tap đúng đích. [Bằng chứng](evidence/t32/live-fcm-status.json). Đây là QA trên schema tổng hợp riêng, không kiểm bằng tài khoản/dữ liệu người dùng thật và không phải phê duyệt phát hành.
- FCM có thể retry sau timeout; tag theo event hạn chế card trùng nhưng không bảo đảm exactly-once. Không thu hồi chắc được card đã accepted trước logout/block; tap luôn kiểm quyền lại.
- Raw token cần để gửi nên có trong DB registry; bảo vệ DB/backup theo quyền vận hành hiện có. T32 không tự đổi cơ chế quản trị hay lưu phiên.
- MySQL 8, crash/multi-replica, provider outage thật và Android denied/offline/force-stop không được nghiệm thu live. MariaDB fixture không thay chứng cứ vendor MySQL 8.
- Chất lượng AI tiếng Việt còn giới hạn đã ghi PRE-T32; không hạ ngưỡng hoặc bật Risk Score chưa hiệu chỉnh. Không tự permanent purge hoặc auto-enforcement.
- Source/uploads có thêm artifact do suite và có thể do tiến trình dev đồng thời; không xóa file cũ/không rõ nguồn. Danh sách tách trong changed-files evidence, không gộp thành sửa source có chủ đích.

Đối chiếu test/lỗi/skip tại [T32_TEST_CASES.md](T32_TEST_CASES.md); điều kiện nghiệm thu thật tại [runbook](T32_FCM_TWO_EMULATOR_E2E.md). Không thay guard, auth, migration đã áp dụng, dependencies hay lockfiles.

Lượt tiếp tục: Admin review ACCEPT/REJECT qua HTTP thật, owner API/inbox khớp kết quả; A đọc decision/appeal của B đều 404. Bài ACCEPT đọc được bởi A, bài REJECT trả 404. Credential chỉ đọc đúng file chủ dự án chỉ định sau khi việc tìm kiếm credentials ở thư mục cá nhân bị auto-review từ chối; không tìm tiếp hoặc vượt chặn. Không xuất JWT/raw token/private key/credential path/provider body vào evidence. DB chính vẫn 0 registry/3 event/0 delivery sau kiểm read-only.
