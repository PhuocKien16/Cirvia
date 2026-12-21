# T24 — đề xuất API review báo cáo

Trạng thái: **ĐÃ DUYỆT ngày 18/11/2026**: “Duyệt 2 API/policy, mutation chỉ H2”. Prompt T24 §0.6, §1 và §4 yêu cầu duyệt endpoint/hợp đồng mới; phần list hiện có vẫn triển khai độc lập.

Đã xác minh: POST `/api/v1/reports` giữ nguyên luồng Flutter. GET `/api/v1/admin/reports?state&page&size` trả Spring Page<ReportResponseDto>, ADMIN-only; size hiện được giới hạn 1–50, chỉ có filter state. Chưa có GET detail hoặc review. State thực: PENDING, REVIEWED, RESOLVED, DISMISSED. Schema/entity đã có reviewed_by, reviewed_at, resolution_note; không cần migration.

## Thay đổi nhỏ nhất xin duyệt

1. **GET `/api/v1/admin/reports/{id}`**, chỉ ADMIN, trả:

   `{ report: ReportResponseDto, targetPostId: number|null, targetVisibility: PUBLISHED|HIDDEN|DELETED|null, targetText: string|null }`.

   Dùng ReportResponseDto hiện có; trường context lấy từ quan hệ thực để mở T23 post detail/Comments theo postId. Nếu target mất hoặc deleted, UI hiển thị “Nội dung không còn khả dụng”. Không thêm endpoint content trùng T23, không thêm PII/secret hoặc lịch sử giả.

2. **PATCH `/api/v1/admin/reports/{id}/review`**, chỉ ADMIN.

   Input `{ expectedState: ReportState, state: ReportState, resolutionNote?: string }`, note tối đa 1000 ký tự. Output 200 cùng DTO detail ở trên; reviewer lấy từ principal server, reviewedAt do server cấp. Không nhận reviewedBy/createdAt/targetId từ client để ghi đè.

   Policy: PENDING → REVIEWED hoặc DISMISSED; REVIEWED → RESOLVED hoặc DISMISSED. RESOLVED/DISMISSED kết thúc, không reopen trong T24. REVIEWED = đã xem xét, RESOLVED = ghi nhận đã giải quyết báo cáo, DISMISSED = bác bỏ báo cáo; **không chuyển trạng thái/xóa bài, bình luận hoặc khóa user**.

   Transaction lock row report; actual state khác expectedState trả 409 và UI refetch/explain. Cả chuyển trạng thái không hợp lệ và thiếu/sai field trả 400; ID không tồn tại 404; USER/anonymous 403. Nếu note bị bỏ qua giữ note hiện có, chuỗi rỗng xóa note. Lưu actor/date/note gần nhất bằng field hiện có, không tuyên bố có audit trail đầy đủ.

Không mở rộng global search/type/reason filter backend lúc này: UI chỉ state filter toàn hệ thống; type/reason filter nếu có phải ghi rõ là trên trang đã tải. KPI dùng totalElements từ các truy vấn state thật, không đếm một trang.

V4 hiện có UNIQUE `(reporter_id, post_id, state)` và `(reporter_id, comment_id, state)`: nếu report khác của cùng người gửi/nội dung đã chiếm trạng thái đích, phải trả 409 và giữ nguyên report hiện tại. Kiểm tra trước và giữ rollback khi DB phát hiện race; không merge/xóa report để vượt constraint. Đây là giới hạn schema hiện có, không đề nghị tự sửa V4 hoặc chạy migration trong T24.

## Phạm vi và kiểm thử

Không MySQL schema/Flyway, không thay POST reports/mobile/auth, không sửa T22/T23 actions. Mọi admin operation kiểm tra quyền tại backend. Tái sử dụng T23 PostDetailDialog/safe media và route Comments theo postId; thao tác xóa nội dung tiếp tục ở T23, xác nhận riêng, không tự thực hiện khi review.

Đề nghị **mutation chỉ kiểm thử H2** bằng backend tests, không dùng fixture H2 làm ảnh nghiệm thu MySQL. MySQL dev chỉ GET + mở/hủy confirmation, không tự review báo cáo thật hoặc tạo report giả. Nếu cần thử review trên MySQL, phải chỉ định báo cáo và quyết định nghiệp vụ cụ thể với phê duyệt riêng.

File dự kiến: reports admin controller/service/repository, request/detail DTO, test quyền/lifecycle/concurrency/compatibility; OpenAPI sau duyệt. Frontend features/reports, hai dòng route/nav trong shell hiện có, PrimeVue Toast hiện có trong dependency (không nâng package). Không W1/T25/chat.
