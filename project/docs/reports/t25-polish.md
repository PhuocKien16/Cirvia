# T25-POLISH — kết quả hoàn thiện AI Moderation

18/11/2026, Asia/Bangkok. Chỉ T25-POLISH. Không viết lại module, không triển khai T27.

## Risk Score và phần cần duyệt

Runtime `/admin/moderation/status` trả enabled=true, keyConfigured=true, storageState=READY, observeOnly=true,
nhưng rankingEnabled=false. application.yml để ranking tắt, version unconfigured, không có bộ trọng số/ngưỡng
mặc định; ruleVersion có hậu tố :no-score. ModerationPolicy chủ động trả riskPriorityScore=null trong trường
hợp này. Category scores vẫn được lưu/đọc bình thường, không có lỗi mất dữ liệu ở MySQL hoặc View.

Đã lập [đề xuất Risk Scoring có thể giải thích và kiểm thử](../decisions/0034-t25-polish-risk-scoring-proposal.md):
S = 100 × max(w[c] × p[c]), tái sử dụng thuật toán tùy chọn đã có. Đề xuất nêu điều kiện dữ liệu đầy đủ, tính
đơn điệu/giới hạn, nhóm đóng góp, version cấu hình bất biến, unknown/input type, làm tròn và kiểm thử biên.
Chưa bật scoring, sửa ModerationPolicy/ModerationProperties, đặt hệ số/ngưỡng hoặc tính lại lịch sử.

Cần chủ dự án duyệt bộ w[c], version, ngưỡng và quan hệ score/priority/recommendation, validation unknown,
quy tắc làm tròn/giải thích và tiêu chí đánh giá trước khi triển khai/bật. Không hiệu chỉnh bằng hai mẫu smoke
test lành mạnh. Numeric score hiện vẫn null đúng yêu cầu; đây là phần còn chờ phê duyệt.

Điểm gốc OpenAI 0–1 và điểm tổng hợp Cirvia 0–100 được ghi nhãn riêng. Giữ nguyên JSON keys/giá trị số/
nullable flags và category_applied_input_types. UI có tooltip đủ số và mục JSON điểm gốc, không gán 0 khi
chưa cấu hình hoặc lỗi. Cơ sở mô tả raw scores và lưu ý hiệu chỉnh khi model thay đổi:
[OpenAI Moderation guide](https://developers.openai.com/api/docs/guides/moderation).

## Các thay đổi đã hoàn thành

- Việt hóa 13 category và lý do đánh giá tại presentation. Mã kỹ thuật vẫn giữ trong DTO/MySQL, bộ lọc,
  reasonCodes và JSON; detail hiển thị cả tên Việt và mã. Nhóm chưa biết tên giữ mã gốc.
- Thêm duy nhất field chỉ đọc `sourceState` vào Summary của list/detail, cập nhật OpenAPI. Không endpoint
  mới, không schema/column/entity persistence mới. Service/source adapters phân biệt CURRENT, EDITED,
  DELETED, PARENT_DELETED, UNAVAILABLE, ANALYSIS_SUPERSEDED từ metadata/fingerprint.
- UI có thông điệp riêng cho từng trạng thái. Không suy diễn source mất thành “đã xóa”, không gọi một analysis
  đổi cấu hình là “nội dung đã sửa”. Nguồn không khả dụng không hiện nhãn “Đang hiển thị”. Nội dung edited chỉ
  mở bài hiện tại qua nút ghi rõ phiên bản; văn bản mới không gắn với score cũ.
- HTTP 403 hiển thị hạn chế quyền, HTTP 401 hiển thị phiên không hợp lệ/hết hạn; state xóa cache dữ liệu nội bộ.
  404 analysis là không tìm thấy bản phân tích, khác với source không khả dụng trong một response 200.
- HIDDEN vẫn được ADMIN xem theo quyền có sẵn. Không thay đổi ADMIN enforcement, route/auth guard,
  quyết định visibility, quyền USER hoặc workflow T26. Observe-only được giữ nguyên.

## Kiểm thử chạy thật

Chỉ tạo một bài mới #12 và một bình luận mới #23 qua API nội dung hiện có, dùng ADMIN đã đăng nhập hợp lệ.
Hai lần lưu nội dung tự động gọi OpenAI sau commit, lưu analysis #4 và #5; cả hai COMPLETED, flagged=false,
ALLOW/LOW, sourceState=CURRENT, publicationStatus=PUBLISHED, score Cirvia=null. Tiếng Việt UTF-8 của post/
comment khớp request. Tổng **2 request OpenAI**, mỗi record providerAttempts=1, không chạy lại batch.
Luồng USER và USER bị từ chối ADMIN APIs được xác nhận bằng integration tests cô lập; không tạo/reset tài
khoản USER để phục vụ kiểm thử thật.

Đối chiếu SELECT chỉ đọc trực tiếp MariaDB: hai bản category_scores/category_flags JSON khớp chính xác DTO
và JSON được hiển thị trong Chrome. Không mock/seed history hoặc ghi bản phân tích bằng SQL.

KPI hiện tại: completed=4, needsReview=0, highPriority=0 trên tập latest-per-job; history có 5 bản ghi, gồm
4 COMPLETED và 1 lỗi xác thực lịch sử có từ trước task. Số phân tích không phải số nội dung đang công khai.

Đã kiểm tra dữ liệu thật qua API và Chrome:

| Kiểm tra | Kết quả |
|---|---|
| Tìm exact source ID/request ID, lọc POST/COMMENT/category | Query server trả đúng record/tập phù hợp |
| Dropdown category tiếng Việt | Gửi mã harassment/threatening thật; không gửi nhãn Việt làm mã |
| Hai kiểu sort | Query/order và kết quả real khớp thời gian/priority ordering |
| Phân trang API | page=0/1, size=1 là hai record khác nhau, khớp thứ tự trang đầy đủ |
| Paginator UI Next/Prev | Đọc trang thật, không đổi KPI toàn tập; dataset nhỏ nên dùng query size=1 của production store để kiểm thử nút mà không tạo thêm history |
| Detail bài/bình luận mới | Văn bản/model/request ID/category numbers khớp dữ liệu thật; Việt hóa đủ 13 nhóm, mã gốc giữ nguyên |
| Nguồn đã xóa có trong DB | analysis #1 hiện DELETED, văn bản không lộ; dùng metadata thực, không đổi/xóa nội dung cũ để tạo testcase |
| Bình luận có bài gốc đã xóa | analysis #3 hiện PARENT_DELETED; không gán chính bình luận là đã xóa, không hiển thị nhãn đang công khai |
| Anonymous đọc AI history | HTTP 403, không trả category/result nội bộ |
| Chrome responsive | 1440/390px không overflow trang; 0 JS exceptions, 0 failed requests |

Các trạng thái EDITED, UNAVAILABLE, ANALYSIS_SUPERSEDED và source có deletedAt nhưng visibility chưa cập
nhật được xác minh bằng test cô lập. Không chỉnh sửa/xóa nội dung thật để dựng các trạng thái này. Metadata
DELETED/PARENT_DELETED của nội dung cũ được đọc như đang có, không suy luận nguyên nhân ai thay đổi.

## Build/test và phạm vi bảo vệ

| Lệnh/kiểm tra | Kết quả |
|---|---|
| Maven offline package, test *Moderation* và hai T26 pure policies | BUILD SUCCESS; 104 pass, 0 fail, 0 skip (72 moderation, 32 policies) |
| npm run test -- --run | 100 pass, 10 files; gồm 11 case mới T25-POLISH |
| npm run build | Thành công; cảnh báo bundle >500 kB hiện có |
| Parser OpenAPI YAML và các moderation route/schema | Hợp lệ, không endpoint mới |
| Flyway history trước/sau | Phiên bản/checksum/success giống nhau, không migration mới được áp dụng |
| Raw JSON API ↔ MySQL ↔ UI | Khớp, không đổi thành phần trăm/điểm tổng hợp hoặc đổi category codes |

104 test Backend bao gồm source-state, deletedAt/parent-deleted, hidden ADMIN context, dữ liệu không lộ khi
không CURRENT, quyền ADMIN/USER, create/edit/comment tự kích hoạt transport + persistence, rollback/dedup,
timeout/error, recovery lease và policy hiện có. Test provider dùng HTTP stub và H2 cô lập, tách khỏi key thật;
hai request OpenAI thật ở trên là lượt smoke test riêng.

Không đổi Flutter/mobile/build, dependency/lockfile, MySQL/Flyway files, scoring config, auth/security hoặc T26
code. File/cache/profile kiểm thử ở backend/target/t25-polish trên E. Không chạy Android/Flutter build/clean.
Giữ các thay đổi chưa commit có trước task. Backend bản T25-POLISH được chạy lại trên 8888 để phục vụ field
sourceState; khi bàn giao sang IDE cần dừng đúng process đang giữ 8888, không chạy hai Backend đồng thời.

Evidence local bị Git ignore: runtime-before.json, live-batch.json, mysql-results.tsv, flyway-before/after.tsv,
backend-tests.log, web-tests.log, web-build.log, browser-test.json và screenshots. Không có key/token trong
các artifact; key hiện có vẫn chỉ ở cấu hình Backend private.

Đối chiếu hash 1.819 file nguồn có thật tại đầu task và 175 file mobile/build: chỉ 20 file T25-POLISH thay
đổi, không có thay đổi source/build Flutter, migration hoặc T26 code. Scoring policy, properties và cấu hình
application.yml giữ nguyên. Việc ghi MySQL chỉ phát sinh từ hai request tạo nội dung được yêu cầu và các job/
analysis do luồng tự động tạo; không SQL sửa schema, cập nhật/xóa nội dung cũ hoặc tạo history giả.

## File thay đổi

```text
backend/src/main/java/vn/cirvia/moderation/ModerationContent.java
backend/src/main/java/vn/cirvia/moderation/service/AdminModerationService.java
backend/src/main/java/vn/cirvia/moderation/README.md
backend/src/main/java/vn/cirvia/posts/service/PostModerationSourceService.java
backend/src/main/java/vn/cirvia/comments/service/CommentModerationSourceService.java
backend/src/test/java/vn/cirvia/moderation/DurableModerationFailureTest.java
backend/src/test/java/vn/cirvia/moderation/DurableModerationIntegrationTest.java
backend/src/test/java/vn/cirvia/moderation/ModerationSourceAvailabilityTest.java
backend/src/test/java/vn/cirvia/moderation/ModerationSourceStateTest.java
web-admin/src/features/moderation/domain/moderation.ts
web-admin/src/features/moderation/data/moderation-api-repository.ts
web-admin/src/features/moderation/application/moderation-state.ts
web-admin/src/features/moderation/presentation/moderation-format.ts
web-admin/src/features/moderation/presentation/views/ModerationView.vue
web-admin/src/features/moderation/README.md
web-admin/tests/fix-t25b-pipeline.test.ts
web-admin/tests/t25-polish.test.ts
project/contracts/openapi.yaml
project/docs/decisions/0034-t25-polish-risk-scoring-proposal.md
project/docs/reports/t25-polish.md
```

Backend cuối đang chạy cổng 8888, PID 8668 tại thời điểm bàn giao; xác minh PID/cổng thực tế trước khi dừng
để Run lại trong IDE. PID/log hiện tại ở backend/target/t25-polish/runtime-8888.pid và runtime-8888.log.
Chrome headless kiểm thử được đóng sau khi lưu screenshot/evidence; dev server Web Admin được giữ nguyên.
