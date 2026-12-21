# T25-POLISH — trạng thái nguồn và đề xuất Risk Scoring

18/11/2026, Asia/Bangkok. Chỉ hoàn thiện moderation hiện có. **Phần chấm điểm dưới đây là đề xuất chờ duyệt;
không bật ranking, đặt trọng số/ngưỡng hoặc tính lại lịch sử trong task này.**

## Đã kiểm tra và hoàn thiện

`GET /api/v1/admin/moderation/status` thực tế trả `rankingEnabled=false`, ruleVersion có hậu tố `:no-score`.
Trong application.yml, `app.moderation.ranking.enabled=false`, version=`unconfigured`; không có bộ trọng số
và ngưỡng mặc định. ModerationPolicy chỉ tạo riskPriorityScore khi ranking được bật với cấu hình hợp lệ.
Do đó Risk Score null/“Chưa cấu hình” là trạng thái thiết kế có chủ đích, không phải mất category_scores hoặc
lỗi MySQL. Policy ưu tiên theo cờ hiện có vẫn hoạt động, độc lập với việc chưa bật điểm tổng hợp.

T25-POLISH thêm **một field chỉ đọc** `sourceState` vào Summary dùng chung list/detail, không thêm endpoint
hay cột/bảng. Source adapters phân biệt deletedAt/visibility của nội dung và của bài viết chứa bình luận.
Service so fingerprint với văn bản nguồn được phép để trả:

| Mã dữ liệu | Hiển thị/ý nghĩa |
|---|---|
| CURRENT | Phiên bản hiện tại, text khớp fingerprint và analysis chưa superseded |
| EDITED | Nội dung đã chỉnh sửa; không gắn văn bản mới vào kết quả cũ |
| DELETED | Nội dung đã xóa theo metadata; không phục dựng văn bản |
| PARENT_DELETED | Bình luận còn metadata nhưng bài viết chứa nó đã xóa; không khẳng định chính bình luận đã xóa |
| UNAVAILABLE | Không đọc được nguồn; không suy diễn là đã xóa |
| ANALYSIS_SUPERSEDED | Fingerprint vẫn khớp nhưng bản phân tích đã thay thế, ví dụ đổi phiên bản cấu hình |

HTTP 401 báo phiên chưa hợp lệ/hết hạn; 403 báo hạn chế quyền và xóa dữ liệu cache ở UI. Không trả trạng thái
nguồn riêng cho người không có quyền xem nội bộ. HIDDEN vẫn được ADMIN xem theo quyền hiện hữu, không bị
gắn nhãn “bị hạn chế quyền” chỉ vì đang ẩn. 404 detail là không tìm thấy analysis, khác với source UNAVAILABLE.
Không thay đổi quyền, visibility, enforcement, appeals hoặc workflow T26. Hợp đồng bổ sung ghi trong OpenAPI.

Việt hóa nhãn của 13 nhóm tại presentation; option.value, JSON keys, detectedCategories, reasonCodes và query
category vẫn giữ mã kỹ thuật. Detail hiển thị cả nhãn Việt/mã, tooltip điểm đủ chữ số và JSON điểm gốc.
Category không biết tên vẫn hiển thị mã thật, không tự phân loại hoặc sửa dữ liệu.

## Hai loại điểm cần giữ riêng

`category_scores` là điểm từng nhóm từ OpenAI trong khoảng 0–1; API còn trả cờ và loại đầu vào áp dụng cho
nhóm. OpenAI lưu ý chính sách dùng điểm này có thể cần hiệu chỉnh lại khi model được nâng cấp.
[Nguồn: OpenAI Moderation guide](https://developers.openai.com/api/docs/guides/moderation).

Cirvia giữ nguyên những giá trị gốc trong category_scores JSON và không ghi đè bằng tên Việt, phần trăm,
tổng/điểm chuẩn hóa hoặc giá trị thay cho null. riskPriorityScore là điểm xếp hạng do chính sách Cirvia tạo,
thang 0–100, nullable. Đây là tín hiệu để Admin ưu tiên xem xét, không tuyên bố xác suất vi phạm hoặc một
quyết định xử phạt. FAILED/UNAVAILABLE không nhận điểm 0, ALLOW hoặc mức LOW giả.

## Thuật toán được đề xuất

Tái sử dụng công thức đã có trong ModerationPolicy, không thêm module scoring song song:

```text
p[c] = category_scores[c] nguyên bản
w[c] = trọng số mức độ nghiêm trọng được duyệt, 0 <= w[c] <= 1
contribution[c] = w[c] * p[c]
RiskScoreCirvia = 100 * max(contribution[c])
```

Max giúp một nhóm có tín hiệu lớn không bị trung bình hóa bởi các nhóm khác, đồng thời không cộng hai lần
tín hiệu của nhóm cha/con. Nhóm đóng góp lớn nhất cùng p[c], w[c], version tạo thành giải thích của điểm.
Khi nhiều nhóm đồng hạng, trả đủ các nhóm đồng hạng theo mã được sắp xếp ổn định. Đây là đề xuất giải thích,
chưa thêm field/contribution/reason code mới vào API hoặc dữ liệu đã lưu.

Trước khi bật cần duyệt các điều kiện đầu vào bổ sung: tập mã hợp lệ, đủ dữ liệu nhóm cần tính, input type
áp dụng, giá trị hữu hạn trong khoảng và cách xử lý category null/unknown. Thiếu dữ liệu không được dùng
getOrDefault(...,0) để khẳng định một nhóm an toàn. Parser hiện kiểm tra đủ các category đã biết; Ranking
configuration hiện chưa kiểm tra đầy đủ việc mã trọng số nằm trong tập đó. Cần hoàn thiện validation này ở
bước triển khai được duyệt, thay vì chỉ đổi enabled=true bằng một cấu hình tùy ý.

Không chọn giá trị w[c], T_medium, T_high trong task này. Nếu dùng ngưỡng cho ưu tiên thì điều kiện biên đề
xuất là S >= T_high, rồi S >= T_medium; cần duyệt rõ ánh xạ trước khi bật. Giữ nguyên severe-category override
HIGH và rule REVIEW hiện có trong lúc thang điểm chưa được duyệt. Policy hiện chỉ dùng ngưỡng số khi đã có
tín hiệu cần REVIEW; không tự biến một điểm cao thành xóa/ẩn/khóa hoặc thay đổi recommendation. Bất kỳ thay
đổi cách kích hoạt REVIEW theo điểm thay cho cờ cũng cần duyệt riêng, không ngầm thêm vào scoring.

Đầu ra số chỉ được tạo khi analysis COMPLETED và cấu hình được duyệt hợp lệ. Thang 0–100 cho phép S=0 khi
đầu vào thật và hợp lệ đều cho đóng góp 0; khác hoàn toàn với timeout/chưa cấu hình (null). Cần chốt thời điểm
làm tròn so với ngưỡng: schema V13 lưu DECIMAL(6,3), trong khi số gốc OpenAI giữ riêng với độ chính xác JSON.
Không đổi schema để triển khai công thức này.

## Version, kiểm thử và duyệt tham số

Bộ trọng số/ngưỡng cần một version bất biến, giữ cấu hình lịch sử trong source/config được quản lý phiên bản
để giải thích lại score cũ; không chỉ thay các số dưới một tên version đang dùng. V13 đã có model, ruleVersion,
fingerprint, category scores và reasonCodes. Khi cần thêm giải thích vào DTO/JSON hoặc chuẩn hóa precision,
trình rõ phần thay đổi đó trước khi thực hiện. Không tự tạo bảng cấu hình hoặc migration.

Chọn tham số từ tập nội dung tiếng Việt đã được người kiểm duyệt gán nhãn, tách phần dùng chọn tham số và
phần đánh giá giữ lại. Duyệt mục tiêu bỏ sót/báo nhầm từng nhóm cùng khả năng xử lý hàng đợi của Admin.
Không hiệu chỉnh bằng hai bài lành mạnh trong smoke test và không báo precision/recall chưa đo.

Các kiểm thử bắt buộc khi triển khai sau phê duyệt:

- Deterministic và bounded 0–100; p hoặc w tăng không làm điểm giảm khi các đầu vào khác cố định.
- Max không cộng trùng nhóm cha/con; giải thích tái tạo đúng điểm và xử lý đồng hạng ổn định.
- Giữ nguyên raw JSON scores, nullable flags và technical codes; không mutate input.
- Error/timeout/disabled/missing key/invalid score hoặc cấu hình thiếu cho điểm null, không thành ALLOW.
- Kiểm tra đúng tại ngưỡng, sát ngưỡng và sau làm tròn; severe override không bị trọng số nhỏ hạ ưu tiên.
- Version mới không ghi đè score cũ; đổi version/fingerprint làm cache identity đổi đúng.
- Không enforcement và không tự backfill/call lại OpenAI. Nếu muốn tính lại lịch sử từ raw scores, cần duyệt
  riêng cơ chế giữ audit của phiên bản cũ; không UPDATE hàng loạt các record hiện có.

Test của thuật toán/policy hiện hữu dùng cấu hình mang tên test-calibration trong database/stub cô lập; những
con số trong fixture không phải bộ tham số được duyệt cho production. T25-POLISH không sửa ModerationPolicy,
ModerationProperties hay cấu hình enabled/weights/thresholds.

Đầu ra review cần chủ dự án duyệt: công thức max-weighted; tập category và w[c]; version cấu hình bất biến;
T_medium/T_high và quan hệ với priority/recommendation; xử lý unknown/input type; quy tắc làm tròn/giải thích;
tiêu chí đánh giá và chính sách lịch sử. Chưa có bộ tham số đủ thông tin để bật production trong task này.

Kết quả chạy thật và file thay đổi: [báo cáo T25-POLISH](../reports/t25-polish.md).
