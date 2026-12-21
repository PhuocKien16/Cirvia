# T31.9 — Bàn giao enforcement và khiếu nại

Ngày thực hiện: 21/11/2026. Phạm vi theo `t31_9.md`, đề xuất 0045, duyệt V19 sau backup và quy trình 30 ngày; prompt AUTO cho phép tiếp tục T31.10 FCM. AI tiếp tục observe-only, không xóa/ẩn/khóa tài khoản.

## Kết quả triển khai

- Backend lưu case, quyết định, khiếu nại, audit và thông báo trong transaction. UUID + fingerprint chống lặp, revision chống ghi đè trạng thái mới. Backend lấy actor từ phiên hiện tại và kiểm tra ADMIN/owner/recipient.
- HIDE giữ nguồn và các liên kết. ACCEPT ghi quyết định RESTORE và kết quả khiếu nại cùng transaction, khôi phục đúng ID/text/createdAt/reactions; không phát hai thông báo kết quả. REJECT giữ HIDDEN. Parent không khả dụng hoặc nguồn DELETED không được khôi phục.
- REQUEST_DELETE giữ HIDDEN tối thiểu 30 ngày. SOFT_DELETE yêu cầu xác nhận rõ, đủ thời gian và không có appeal đang chờ; giữ bản ghi/media/liên kết. CANCEL_DELETE vẫn HIDDEN. **Permanent purge chưa bật, đúng quyết định của chủ dự án.**
- Bước rà soát cuối bổ sung chặn API DELETE Admin cũ với nguồn đang có active HIDE/hold (409), buộc dùng workflow; nguồn không có hold giữ hành vi soft-delete cũ. Admin comment delete dùng thứ tự khóa post → root → target, tránh chạy đua với HIDE/RESTORE.
- Web Admin: menu Khiếu nại, lọc/phân trang, nguồn gốc và lịch sử, ACCEPT/REJECT có lý do; hộp thoại quyết định chung từ Posts/Comments/Reports. Trạng thái xét duyệt Report độc lập với visibility.
- Flutter: Cài đặt → Nội dung & khiếu nại; xem quyết định và nội dung của chính mình, gửi appeal, xem kết quả; thông báo nội dung trong Tất cả, giữ tab Tin nhắn và số unread Chat riêng. Dùng theme chung Light/Dark.
- Sửa leak snippet nguồn DELETED tại Admin Reports, và chặn dùng POST report để dò nguồn HIDDEN/parent ẩn. Vẫn cho phép báo cáo quấy rối sau block; response tạo report không trả snippet/tác giả nếu người gửi không có quyền đọc nguồn (kiểm thêm ở bước bàn giao cuối). `/uploads` chuyển từ static handler sang kiểm tra tham chiếu hiện tại trước GET/HEAD/Range/conditional. Ảnh staged cần chủ upload/Admin; ảnh nguồn ẩn cần chủ nội dung/Admin; client đọc ảnh bằng transport có xác thực, không gửi JWT sang host ảnh bên ngoài.

## V19 — PASS trên MariaDB thực tế

Backup riêng tư: `.local-backups/t31_9/cirvia-before-v19-20261121-005325.sql`, 132415 bytes; SHA-256 `634ec3fb48857f7dfe0dff58b2b9301db3b3e1a4594f5256acbb44affdbc5851`.

Đã kiểm checksum và restore vào `cirvia_t319_validation_20261121_001`, so sánh fingerprint từng hàng/cột theo PK của **26 bảng cũ**, chạy V19 và validate/replay. Sau đó kiểm backup vẫn khớp DB chính trước áp dụng. DB chính lên V19: 26 bảng cũ không đổi, 5 bảng mới rỗng; replay = 0. Không DROP, backfill, sửa migration V1–V18 hay xóa dữ liệu người dùng.

Migration: `backend/src/main/resources/db/migration/V19__content_enforcement_appeals.sql`. Hợp đồng: `project/contracts/enforcement.openapi.json` và refs trong OpenAPI gốc.

## Kiểm thử thực tế

| Kiểm tra | Kết quả |
|---|---|
| Workflow + policy + private media, H2/MockMvc, không gọi AI thật | PASS: 50 test |
| Reports privacy + review + security | PASS: 19 test |
| Workflow + Reports sau thêm khóa tạo/xóa bình luận | PASS: 21 test (có trùng suite trên, không cộng thành test độc lập) |
| Web Admin Vitest | PASS: 119 test, bao gồm 4 test state mới; repository được mock rõ ràng |
| Vue TypeScript + Vite production build | PASS; cảnh báo kích thước chunk hiện có |
| Flutter VM tests ở bản sao `.guard/t31_7/test-project` | PASS: 26 test (4 workflow + Friends/notification/theme hồi quy) |
| Dart analyze các vùng Flutter thay đổi | PASS: No issues found |
| Backend hồi quy toàn bộ | Lượt đầu: 417 test, 5 FAIL, 18 SKIPPED. Đã sửa chính sách Report qua block, cập nhật kiểm tra staged/private media và cách ly fixture mật khẩu của Comment. Chạy lại 5 suite liên quan: **44 test, 42 PASS, 2 SKIPPED, 0 failure/error**. Không tuyên bố đã chạy lại toàn bộ 417 test sau sửa. |
| Kiểm tra bàn giao cuối cùng với FCM | **53 test, 51 PASS, 2 SKIPPED**, 0 failure/error; gồm **14 workflow** (có guard DELETE cũ), **9 Reports privacy**, Audio/Blocking/FCM. Lượt Reaction no-op sau đó: **28/28 PASS** gồm MariaDB + H2; chi tiết tại T31_10_FCM_REPORT.md. |

Log thực thi: `.guard/t31_9/`. Không chạy Android run/build/clean, không dùng dữ liệu AI giả hay provider live. Test client mock repository không phải kiểm thử Android thực tế.

## API và event bàn giao cho FCM

- ADMIN: GET `/api/v1/admin/enforcement/status`; GET/POST `/admin/posts/{id}/enforcement` và `/admin/posts/{postId}/comments/{id}/enforcement`; GET suffix `/history`.
- Owner: GET `/me/enforcement-decisions[/{id}]`, POST `/enforcement-decisions/{id}/appeals`, GET `/me/appeals[/{id}]`.
- ADMIN appeals: GET `/admin/appeals[/{id}]`, POST `/{id}/review`.
- Inbox: GET `/notifications/content`, GET `/unread-count`, POST `/{id}/read`. Tất cả có prefix `/api/v1`.
- `ContentNotificationWriter.Created(notificationId, recipientId)` được phát trong transaction tạo inbox; FCM phải lưu ý commit, đọc lại source/recipient và chỉ push sau commit. Các loại CONTENT_HIDDEN/RESTORED, DELETE_REQUESTED/CANCELLED, CONTENT_SOFT_DELETED, APPEAL_RECEIVED/ACCEPTED/REJECTED. Không hook AI flagged.

## Giới hạn có chủ đích

- Không permanent purge, không tự xử lý hết 30 ngày, không tự khóa tài khoản.
- Không thể thu hồi bản sao media đã tải trước đó hoặc URL bên ngoài do bên thứ ba quản lý. Ảnh legacy không có metadata/tham chiếu được từ chối thay vì suy đoán quyền từ tên file.
- Chưa thực hiện Android device/UI live test; việc đó cần người dùng chạy bản Android khi có đủ dung lượng. DDL đã kiểm trên MariaDB; transaction/HTTP workflow được kiểm bằng H2/MockMvc.
- Không triển khai T32. Tiếp tục FCM theo standing authorization trong prompt AUTO.
