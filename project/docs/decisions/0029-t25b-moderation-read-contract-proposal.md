# T25B — scaffold và đề xuất hợp đồng đọc moderation

> Historical proposal. FIX-T25B has since authorized Backend/Web integration and the owner separately approved
> V13 after backup. The implemented four-endpoint contract and full-result statistics are recorded in
> [decision 0033](0033-fix-t25b-durable-history.md) and `project/contracts/openapi.yaml`. The text below records
> the earlier gate, not the current runtime state.

Ngày 18/11/2026. **PROPOSAL ONLY — chưa được duyệt, chưa phải API đang tồn tại.**

## Quyết định trong phạm vi T25B

Audit code và OpenAPI của backend dev xác nhận không có API moderation để ADMIN liệt kê kết quả. T25A chỉ có
cache `IN_MEMORY_ONLY`, không phải lịch sử DB. Theo [gate của prompt T25B](../../prompts/webadmin/T25B-Cirvia-AI-Moderation-Center-Codex-FAST-FINAL.md),
chỉ thêm trang thông báo chưa sẵn sàng vào W1, không tạo hàng đợi, DTO hay API repository dựa trên hợp đồng phỏng đoán.

Route `/moderation` nằm trong AdminLayout, kế thừa `requiresAuth/requiresAdmin` và guard hiện hữu. Sidebar và
breadcrumb dùng nhãn “Kiểm duyệt AI”. Đây là phần route/menu được task T25B giao rõ; không đổi thuật toán auth,
session store, HTTP client hoặc các route hiện có. Trang không gọi mạng, không giữ kết quả AI hoặc đưa bí mật ra browser.

## Phụ thuộc cần chủ dự án duyệt riêng

1. Hoàn tất persistence/durable outbox T25A theo [ADR 0028](0028-t25a-moderation-proposal.md) và
   [SQL review V13](0028-t25a-moderation-proposal.sql). V13 là candidate theo repo tới V12; cần đối chiếu vendor,
   Flyway history và backup DB đích trước khi tạo/apply migration trong task được duyệt. Không tạo một V14 chồng
   lên đề xuất chưa được áp dụng, không dùng bảng Reports làm lịch sử AI. Không chạy SQL trong T25B.
2. Thêm service đọc trong module moderation, DTO tường minh và hai GET ADMIN bên dưới, cập nhật OpenAPI khi
   hợp đồng được duyệt. Controller không truy cập cache làm lịch sử, không trả entity hoặc exception/provider body.
3. Kiểm thử quyền, paging/order, stale content, dữ liệu rỗng/lỗi và persistence trên DB test trước khi tích hợp UI.

Các đường dẫn và kiểu bên dưới chỉ phục vụ review. Chúng **không được gọi hoặc khai báo thành hợp đồng production
trong frontend hiện tại**. Không bao gồm trigger thủ công, retry endpoint, quyết định review hoặc enforcement.

## Hợp đồng tối thiểu đề xuất

### GET /api/v1/admin/moderation/analyses

Danh sách bản phân tích mới nhất của mỗi job chưa SUPERSEDED. Mỗi job gắn target + content fingerprint + model +
policy/redaction version theo ADR 0028. Lần thử mới nhất thay lần cũ trong list; detail vẫn truy cập một analysis ID
đã lưu. Các job QUEUED/PROCESSING chưa có analysis không bị biến thành ALLOW hoặc một dòng COMPLETED.

| Tham số | Quy tắc đề xuất |
|---|---|
| `page` | Số nguyên từ 0, mặc định 0. |
| `size` | 1–50, mặc định 10; ngoài khoảng trả 400. |
| `targetType` | Không truyền, POST hoặc COMMENT. |
| `analysisStatus` | Không truyền, COMPLETED, FAILED hoặc UNAVAILABLE. |
| `providerFlagged` | Không truyền hoặc boolean; null ở bản lỗi không khớp false. |
| `priorityLevel` | Không truyền, LOW, MEDIUM hoặc HIGH. |
| `recommendedAction` | Không truyền, ALLOW, WARNING hoặc REVIEW; WARNING chỉ reserved, chưa có policy phát ra. |
| `from`, `to` | ISO 8601 có UTC offset, lọc evaluatedAt theo `[from,to)`; kiểm tra from < to. |
| `order` | PRIORITY_DESC mặc định hoặc EVALUATED_AT_DESC; allowlist tại server, không SQL tùy ý. |

PRIORITY_DESC: priority rank DESC, optional risk score DESC (null cuối), evaluatedAt ASC, analysis ID ASC.
EVALUATED_AT_DESC: evaluatedAt DESC, analysis ID DESC. Đây là **sorted query**, không gọi là Heap.
Lỗi/unknown không có priority giả; có thể lọc trực tiếp analysisStatus để xem lỗi.

Không có global keyword search, category filter, review filter hoặc date bucket trong hợp đồng tối thiểu này.
Nếu bổ sung sau, phải chốt semantics và query/index riêng. Không tải toàn database để lọc phía browser.

Request mẫu chỉ thể hiện query, không tạo dữ liệu:

```http
GET /api/v1/admin/moderation/analyses?page=0&size=10&targetType=POST&order=PRIORITY_DESC
Authorization: Bearer <backend-admin-session>
```

Response 200 được đề xuất bằng schema dưới đây, không phải response đã thu được từ backend:

```ts
type ProposedAnalysisPage = {
  content: ProposedAnalysisSummary[]
  number: number
  size: number
  totalElements: number
  totalPages: number
}

type ProposedAnalysisSummary = {
  id: number                         // ID DB ổn định, không dùng sequence cache của T25A
  jobId: number
  target: {
    type: 'POST' | 'COMMENT'
    id: number
    postId: number | null             // post chứa comment; post dùng chính id
    excerpt: string | null            // tối đa 180 ký tự, null khi nội dung không còn truy cập được
    author: { id: number; displayName: string; avatarId: string | null } | null
    publicationStatus: 'PUBLISHED' | 'HIDDEN' | 'DELETED' | null
    contentAvailable: boolean
    matchesCurrentContent: boolean | null // null nếu không còn nội dung để so fingerprint
  }
  analysisStatus: 'COMPLETED' | 'FAILED' | 'UNAVAILABLE'
  providerFlagged: boolean | null
  recommendedAction: 'ALLOW' | 'WARNING' | 'REVIEW' | null
  priorityLevel: 'LOW' | 'MEDIUM' | 'HIGH' | null
  riskPriorityScore: number | null    // 0–100 nếu ranking đã bật; không phải xác suất vi phạm
  ruleVersion: string
  evaluatedAt: string                // ISO 8601 UTC, ví dụ định dạng ...Z
  validUntil: string | null
  errorCode: string | null            // code kiểm soát bởi backend, không raw upstream text
}
```

`totalElements/totalPages` thuộc tập analysis đã lọc và quy tắc latest-per-job ở trên, không phải tổng post/comment
hoặc tổng mọi lần scan. Paging/count phải dùng cùng điều kiện và snapshot đọc nhất quán trong một response.
Author/content lấy qua service công khai có quyền của module nguồn, không truy cập repository module khác.
Không đưa email hoặc thông tin tài khoản không cần thiết vào DTO.

### GET /api/v1/admin/moderation/analyses/{id}

Trả summary tương ứng cộng các trường detail dưới đây. Content trả qua cùng quyền ADMIN và quy tắc soft-delete
hiện hữu: không phục hồi text đã bị xóa chỉ để hiển thị moderation; trả null, contentAvailable=false khi cần.
Không dùng fingerprint cũ để khẳng định nội dung hiện tại đã được scan.

```ts
type ProposedAnalysisDetail = ProposedAnalysisSummary & {
  contentText: string | null
  sourceFingerprint: string
  configuredModel: string
  redactionVersion: string
  providerModel: string | null
  providerRequestId: string | null
  attemptNumber: number
  providerAttempts: number
  categoryFlags: Record<string, boolean | null> | null
  categoryScores: Record<string, number> | null
  categoryAppliedInputTypes: Record<string, ('text' | 'image')[]> | null
  reasonCodes: string[]
}
```

Giữ nguyên category key chứa `/`; nullable flag không thành false. FAILED/UNAVAILABLE có providerFlagged,
recommendation, priority và risk score null; UI không dựng lý do tự nhiên ngoài reason code server cung cấp.
Score gốc và riskPriorityScore dẫn xuất là hai trường khác nhau. Dù có flag hoặc HIGH, quyết định của Admin
chưa được ghi nhận bởi analysis record.

### Quyền và lỗi

- Áp dụng luật `/api/v1/admin/**` hiện có và kiểm tra ADMIN tại boundary/service phù hợp; route guard không cấp quyền.
- Dùng auth failure format hiện hữu; client xử lý cả 401 và 403 theo flow sẵn có. Backend hiện có thể trả 403 cho
  unauthenticated request ở nhóm path này; không thay toàn cục sang 401 trong task nhỏ này.
- 400: ID/filter/date/order/page không hợp lệ. 404: không tồn tại analysis ID. 200 với text null: analysis tồn tại
  nhưng nội dung nguồn không còn khả dụng. 5xx: lỗi đọc có safe code, không trả giả một page rỗng hoặc tổng 0.
- Không trả API key, token, raw request/response, stack trace hoặc provider exception message. Không ghi chúng vào log.

## Aggregates và manual review ngoài hợp đồng tối thiểu

Không có aggregate hiện tại. Sau hai GET tối thiểu, UI chỉ có list/detail, không có summary cards/chart AI.
Nếu chủ dự án muốn các thẻ tổng quan, có thể duyệt thêm một GET statistics trong cùng namespace: `asOf`,
`totalAnalyses`, `completed`, `providerFlagged`, `highPriority`, `failed`, `unavailable`, cùng from/to và quy tắc
latest-per-job giống list. Server phải đếm toàn tập theo snapshot, không lấy độ dài page, không gọi totalAnalyses
là tổng nội dung đã scan. Không đề xuất số liệu xu hướng/category distribution khi chưa chốt date bucket/timezone.

Không có manualReviewStatus, người review hay lịch sử review AI trong schema hiện tại hoặc V13 proposal.
ReportState PENDING/REVIEWED/RESOLVED/DISMISSED là nghiệp vụ Reports riêng. Không thêm một PENDING giả vào AI.
T25B chỉ đọc; mọi hành động Approve/Hide/Delete/Warn/Appeal và thay đổi review history cần task/phê duyệt riêng.

## Tiêu chí mở dependency gate

- Migration được chủ dự án duyệt, kiểm chứng vendor/history và persistence/outbox được triển khai, không mất job
  qua commit/restart, giữ hành vi observe-only và lỗi AI không làm hỏng request đăng.
- Hai GET trả persisted records với ADMIN thật; anonymous/USER bị từ chối, session hết hạn được xử lý đúng.
- Test server xác nhận filter/page/count/sort ổn định, nullable/error/stale/missing content, không thay Reports
  hoặc visibility. Kiểm thử query trên MySQL test, không tạo dữ liệu giả trong MySQL dev của người dùng.
- Chốt OpenAPI/DTO từ implementation thực tế; frontend mới thêm repository/composable và list/detail đúng contract.

T25B hiện dừng ở scaffold và đề xuất; kết quả kiểm tra nằm trong [báo cáo T25B](../reports/t25b-ai-moderation-center.md).
