# 05 Kiến trúc dữ liệu và API sơ bộ
## Mức độ hoàn thiện
Công nghệ nền đã chốt theo bảng của người dùng. ERD dưới đây là danh mục thực thể/quan hệ, chưa phải DDL cuối. Các route là đề xuất để hoàn thiện OpenAPI tuần 2, chưa được triển khai. Không dùng tài liệu này để tuyên bố hệ thống đã an toàn hoặc build thành công.

A triển khai schema/hợp đồng lõi. Các mục bổ sung chat/call cuối tài liệu là B; không bắt buộc tạo bảng hoặc chạy spike realtime ở A.

## Kiến trúc trách nhiệm
Flutter → REST API Spring Boot; Vue → cùng REST API. Kênh realtime chat/signaling được bổ sung cạnh REST theo D09; REST vẫn là đường tải lịch sử/bù dữ liệu. Spring Security xác thực/phân quyền; service xử lý nghiệp vụ; repository truy cập MySQL. Backend gọi Cloudinary và provider AI. Không có truy cập DB trực tiếp từ client. Âm thanh sử dụng đường media riêng theo D09, không truyền như JSON chat qua REST và không lưu thành blob MySQL.
Web: presentation → application/composable → domain repository interface → data/API adapter → Axios dùng chung. Mobile: screen/widget → controller → repository interface → data adapter → HTTP client dùng chung.
Cấu trúc: backend/, web-admin/, mobile/, project/{contracts,design,docs,infra,prompts}, scripts/. Các file AGENTS.md ở root và từng app giữ tại vị trí hiện có. Không tự di chuyển code khi chỉ được giao UI.
## Dữ liệu chính
| Thực thể | Trường nghiệp vụ tối thiểu | Quan hệ và ràng buộc |
|---|---|---|
| users | id, email_normalized, password_hash, display_name, bio, avatar_id, role, timestamps | email unique; role USER/ADMIN |
| sessions | id, user_id, expires_at, revoked_at và trường theo D01 | Không lưu token bí mật plain text nếu dùng refresh token |
| media_assets | id, owner_id, provider_id, metadata, state | Provider ID duy nhất; không lưu secret; track orphan |
| posts | id, author_id, text, image_id, revision, visibility, deleted_at, timestamps | Tác giả FK; tối đa một ảnh |
| comments | id, post_id, author_id, text, revision, visibility, deleted_at | Bài cha FK; một cấp |
| post_likes | user_id, post_id, created_at | Unique(user_id,post_id) |
| reports | id, reporter_id, post_id/comment_id, revision, reason, detail, state, outcome | Exactly one target; chống báo cáo đang mở trùng |
| moderation_jobs | id, target, revision, input snapshot/hash, state, attempts, next_run_at, lease_until | Claim nguyên tử; chống job lặp cùng input |
| ai_predictions | id, job_id, model/provider, labels/scores, timestamps | FK job; kết quả đúng revision |
| rule_hits | id, target, revision, rule_name/version, evidence | Nguồn quy tắc riêng AI |
| moderation_cases | id, target, revision, state, priority, version, verdict | Một case mở/target/revision; concurrency version |
| case_sources | case_id, report_id/prediction_id/rule_hit_id | Một source hợp lệ trên mỗi liên kết; FK |
| moderation_actions | id, case_id nullable, actor_id, type, reason, target/user, starts_at, ends_at, reversed_at | Lưu dấu vết; không sửa lịch sử để che quyết định |
| appeals | id, action_id, appellant_id, reason, state, response, reviewer_id | action_id unique; chủ quyết định |
| notices | id, recipient_id, action/appeal reference, created_at, read_at | Đọc chỉ cho người nhận |
| audit_logs | id, actor_id, action, target, time, request_id | Chỉ ghi thêm qua nghiệp vụ, không UI sửa/xóa |

Quan hệ chính: user có nhiều post/comment/report; post có nhiều comment/like; target có nhiều revision/job/case; case có nhiều source/action; action có tối đa một appeal. Các cặp target post/comment phải có FK thật và ràng buộc exactly-one, không dùng type+id tùy ý mà bỏ tính toàn vẹn.
Ràng buộc một record đang mở cần thiết kế MySQL cụ thể (generated key/index hoặc locking phù hợp), không chỉ kiểm tra SELECT rồi INSERT mà bỏ race. Schema chi tiết cần chốt trước migration V1.
Chỉ mục dự kiến: posts(visibility,created_at,id), comments(post_id,visibility,created_at,id), reports(reporter_id,state), cases(state,priority,created_at), jobs(state,next_run_at), notices(recipient_id,created_at). Đánh giá truy vấn thật trước tối ưu thêm.

## Nhóm API dự kiến
Base /api/v1. Mọi API trừ đăng ký, đăng nhập và health yêu cầu xác thực theo thiết kế D01.
| Nhóm | Method và route đề xuất | Quyền |
|---|---|---|
| Health | GET /health | Anonymous; chỉ process health |
| Auth | POST /auth/register, /auth/login, /auth/logout; GET /auth/me | Theo tác vụ; role không do client chọn |
| Profile | GET/PATCH /me; GET /users/{id}/profile | USER; public DTO giới hạn |
| Media | POST /media/images | USER hoạt động; kiểm tra owner khi gắn ảnh |
| Posts | GET/POST /posts; GET/PATCH/DELETE /posts/{id}; GET /me/posts | Visibility/owner tương ứng |
| Comments | GET/POST /posts/{id}/comments; PATCH/DELETE /comments/{id} | Parent visibility/owner |
| Likes | PUT/DELETE /posts/{id}/like | USER hoạt động; idempotent |
| Reports | POST /reports; GET /me/reports; GET /me/reports/{id} | Chủ báo cáo; chống target giả |
| Notices | GET /me/notices; GET /me/decisions/{id} | Người nhận/chủ quyết định |
| Appeals | POST /decisions/{id}/appeals; GET /me/appeals; GET /me/appeals/{id} | Chủ quyết định/khiếu nại |
| Admin read | GET /admin/dashboard, /admin/users, /admin/users/{id}, /admin/posts, /admin/comments, /admin/reports, /admin/cases, /admin/cases/{id}, /admin/appeals, /admin/appeals/{id}, /admin/audit-logs | ADMIN |
| Admin write | POST /admin/cases/{id}/decisions; POST /admin/users/{id}/actions; POST /admin/content-actions; POST /admin/appeals/{id}/resolution | ADMIN, lý do/version bắt buộc |
| Job retry | POST /admin/jobs/{id}/retry | ADMIN; chỉ job lỗi hợp lệ |

POST /media/images trả mediaId để attach; ownership và state kiểm tra khi sử dụng. Upload preview không coi asset công khai vĩnh viễn; D03 chốt trước.
Các action endpoints cần schema phân biệt theo type, không nhận payload tùy ý. Chỉ update fields cho phép. expectedRevision/expectedVersion dùng chống ghi đè; conflict trả 409.
## Quy ước hợp đồng dự kiến
JSON camelCase; DTO response không chứa password hash/secret. Error đề xuất {code,message,fieldErrors,requestId}; không stacktrace. Page đề xuất {items,page,size,totalElements,totalPages}. 201 khi tạo, 204 khi xóa/logout thành công nếu không body; 400 validation; 401 thiếu/hết xác thực; 403 bị cấm; 404 không tồn tại/không được tiết lộ; 409 xung đột; 429 vượt giới hạn. Chốt nhất quán trong OpenAPI trước codegen.
Ví dụ tạo bài: {text,imageId?}; server lấy author từ phiên. Ví dụ sửa: {text,imageId?,expectedRevision}; phải định nghĩa rõ imageId omitted giữ nguyên, null gỡ ảnh trong OpenAPI.
Không quyết định lưu token trong localStorage theo thói quen. Chưa thêm refresh endpoint cho tới khi D01 chốt.

## Quyết định cần hoàn tất
| Mã | Vấn đề | Trạng thái | Khi phải xong | Đầu ra |
|---|---|---|---|---|
| D01 | Auth web/mobile: cookie/token, lưu/thu hồi phiên, CSRF/CORS, password encoder | Mở | Trước auth tuần 3 | ADR và threat cases, logout thật |
| D02 | Flutter state/router/HTTP và phiên bản toolchain tương thích | Mở | Trước bootstrap client | ADR, manifest và lockfile thật |
| D03 | Ảnh Cloudinary: truy cập, ảnh bị ẩn, cleanup, quota | Mở | Trước upload tuần 4 | Thử nghiệm upload/access và policy |
| D04 | Provider AI, tiếng Việt, nhãn, chi phí/quota, dữ liệu gửi ra ngoài | Mở | Spike tuần 2 | Kết quả 30–50 câu, quyết định tích hợp |
| D05 | ERD, state/ràng buộc, trường thời gian và indexes | Sơ bộ | Cuối tuần 2 | ERD + từ điển + migration plan |
| D06 | OpenAPI, DTO/error/page và endpoints | Sơ bộ | Cuối tuần 2; hoàn thiện trước mỗi module | Schema có ví dụ và quyền |
| D07 | Chống gửi tạo bài trùng khi retry, concurrency worker/case | Mở | Trước tạo bài/job | Thiết kế idempotency key/locking và test |
| D08 | Demo local/LAN và triển khai thử nghiệm, HTTPS/secret/backups | Mở | Local tuần 2; bàn giao trước tuần 9 | Runbook kiểm tra trên thiết bị |

Không cần chờ mọi quyết định để viết đặc tả UI; không được triển khai phần phụ thuộc khi quyết định liên quan chưa rõ. Người thực hiện ghi quyết định và lý do ngắn, giữ công nghệ đã chốt.

## Migration và nguồn dữ liệu
Flyway sau khi schema chốt; không chỉnh migration đã chạy; seed demo tách cấu hình production; không dùng ddl-auto=update thay lịch sử schema. Demo dùng tài khoản/nội dung tổng hợp. Sao lưu và thử khôi phục trước bàn giao. Kiểm tra engine MySQL thực tế nếu dùng công cụ đóng gói khác; không gọi mọi server là MySQL chỉ vì tên nút UI.

## Thiết kế dữ liệu dự kiến cho B1 và B2
| Thực thể | Nội dung | Ràng buộc |
|---|---|---|
| conversations | id, type=DIRECT, directPairKey, nextSequence, timestamps | directPairKey unique từ cặp USER; chưa tạo nhóm |
| conversation_members | conversationId, userId, joinedAt | Unique cặp; DIRECT có đúng hai USER khác nhau; service kiểm soát |
| messages | id, conversationId, senderId, clientMessageId, sequence, kind=TEXT/IMAGE, text nullable, mediaId nullable, createdAt | Unique sender/clientMessageId và conversation/sequence; membership |
| conversation_read_states | conversationId, userId, readUpToSequence | Một record/thành viên; cập nhật không giảm |
| user_blocks | blockerId, blockedId, createdAt | Unique cặp có hướng; không tự block |
| calls | id, conversationId, callerId, calleeId, state, version, invitedAt, connectedAt, endedAt, endReason | Hai thành viên; version chống race; không audio |
| active_call_slots | userId, callId | Một call active/user; claim cả hai nguyên tử, cleanup sau crash |

Khi bước sang B1, thêm hỗ trợ MESSAGE cho report/case bằng migration mới có message_id FK, backfill nếu cần và constraint exactly-one; giữ dữ liệu và payload post/comment cũ. A chỉ đóng gói xử lý từng loại target trong service để bổ sung được, chưa thêm FK vào bảng message chưa tồn tại. Không thêm endpoint cho admin đọc chat đại trà. Action target message chỉ WARN/SUSPEND hoặc NO_VIOLATION; không HIDE/RESTORE. Quy tắc unique report/case áp dụng tương tự target message, message revision=1 vì v1 chưa sửa tin.
REST dự kiến: POST/GET /conversations; GET /conversations/{id}/messages?afterSequence=...; POST /conversations/{id}/messages; PUT /conversations/{id}/read; PUT/DELETE /users/{id}/block; POST /calls; POST /calls/{id}/accept hoặc decline/cancel/end; GET /me/calls. Schema/kênh send thật chốt D09, không tạo hai đường ghi không thống nhất; nếu có REST và realtime dùng chung command service.
Sự kiện dự kiến: message.created, message.read, call.invited, call.stateChanged. Mọi payload có eventId và object version/sequence; không nhúng credentials dài hạn vào URL/log. Client reconnect phải lấy snapshot/trạng thái hiện tại. Web admin không cần realtime chat UI.

## Quyết định bổ sung
| Mã | Vấn đề | Khi cần chốt | Kết quả |
|---|---|---|---|
| D09 | Transport realtime chat và giải pháp media gọi thoại, self-host/provider, điều kiện mạng | Đầu B1 thử chat; đầu B2 thử audio sau G-B1 | Thử hai client và hai mạng; quota/cost/relay/SDK/privacy và quyết định |
| D10 | Presence, timeout call, reconnect, xử lý nhiều phiên của một user | Trước triển khai chat/call | State machine/timeouts; kế thừa chính sách phiên D01, không tự thu hẹp số phiên lõi khi thêm chat |
| D11 | Báo cáo tin nhắn riêng, giữ bằng chứng, giới hạn admin, chính sách media | Trước migration/message report | Quyền và test riêng tư; không ghi âm, không scan toàn bộ chat bằng AI |

Không chọn thư viện RTC hoặc nhà cung cấp trong lúc làm UI. Nếu chọn media tự quản cần chứng minh kết nối qua NAT/relay trong spike; nếu dùng provider cần chứng minh token/media access và giới hạn sử dụng. Mẫu UI/mock không thay thử nghiệm cuộc gọi thật. Ghi ranh giới module communication/calls từ baseline; chỉ tạo implementation thực ở B sau G-A. Không bắt lõi import module chat hoặc đòi cấu hình chat khi khởi động.

## Hợp đồng nâng cấp từ A sang B
A dùng ID tài khoản ổn định, session service và AccountPolicy API nội bộ không phụ thuộc UI. Không thêm danh sách tin nhắn/hội thoại vào User entity/response lõi. Chat tham chiếu userId; không tạo hệ đăng nhập riêng.
B bổ sung namespace API /api/v1/conversations, /messages (theo phạm vi hội thoại), /calls và event schema riêng. Không đổi payload /posts để phục vụ chat. Bổ sung trường optional phải kiểm tra client cũ chấp nhận; thay đổi breaking phải version/migrate có kế hoạch.
conversation_members giúp tránh gắn mô hình tin nhắn vào đúng hai cột participant, nhưng không có nghĩa nhóm chỉ cần bật cờ: nhóm ở C vẫn phải thiết kế quyền, vào/rời nhóm và lịch sử.
Tham khảo [08 Quy tắc mở rộng](08-kien-truc-mo-rong-va-quy-tac-ai.md) trước mọi task tích hợp.
