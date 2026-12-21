# Dashboard activity analytics

Phê duyệt: yêu cầu Dashboard ngày 22/11/2026; phần “Chốt” trong hội thoại giới hạn **Ngày / Tháng / Năm**, thay lựa chọn Tùy chỉnh trong prompt gốc. Không thay các endpoint hoặc workflow cũ.

`GET /api/v1/admin/dashboard/activity?mode=MONTH&period=2026-11`

- JWT/session hợp lệ, role ADMIN ở filter hiện có và service. USER/anonymous: 403 theo convention hiện hành.
- `mode`: DAY (mặc định), MONTH, YEAR. `period` tương ứng `yyyy-MM-dd`, `yyyy-MM`, `yyyy`; thiếu thì dùng lịch hiện tại tại `Asia/Ho_Chi_Minh`.
- Calendar strict, năm 1971–9998, hỗ trợ năm tương lai không có dữ liệu; sai format/ngày/năm/mode/param không hỗ trợ hoặc param lặp: 400. Không có CUSTOM/from/to/granularity tùy ý.
- Response private/no-store, record DTO; OpenAPI runtime sinh schema từ controller.

```json
{
  "mode": "MONTH",
  "timezone": "Asia/Ho_Chi_Minh",
  "startInclusive": "2026-10-31T17:00:00Z",
  "endExclusive": "2026-11-30T17:00:00Z",
  "granularity": "DAY",
  "resolvedReportsComplete": true,
  "unbucketedResolvedReports": 0,
  "buckets": [
    {"start":"2026-10-31T17:00:00Z","label":"01/11","newPosts":0,"newReports":0,"resolvedReports":0}
  ]
}
```

Ví dụ trên minh họa **schema**, chỉ rút gọn còn một bucket; không phải response đã đo hay mock production. API luôn trả đầy đủ bucket theo thứ tự, gồm bucket zero: DAY theo giờ (24 trong lịch VN hiện tại), MONTH 28–31 ngày, YEAR 12 tháng. Boundary là Instant UTC; label theo lịch VN.

| Trường | Nguồn / nghĩa |
|---|---|
| newPosts | COUNT primary rows posts theo created_at, mọi visibility còn lưu kể cả hidden/soft deleted; không khôi phục record đã purge |
| newReports | COUNT reports theo created_at, mọi state |
| resolvedReports | COUNT reports state RESOLVED hoặc DISMISSED theo reviewed_at cuối cùng; REVIEWED là trung gian, không được tính |
| resolvedReportsComplete | false nếu tồn tại report terminal thiếu reviewed_at, created_at trước endExclusive nên có thể thuộc kỳ nhưng không tái dựng được |
| unbucketedResolvedReports | Số record thiếu mốc nêu trên; khi >0 mọi resolvedReports trong kỳ là null (unavailable), hai metric khác vẫn trả số thật |

Không lấy updated_at thay review time, không đếm số thao tác review, không join nhân record. Workflow hiện cấm chuyển tiếp sau RESOLVED/DISMISSED nên reviewed_at của final disposition ổn định; mỗi report chỉ được đếm một lần. Nếu tương lai cho reopen, hợp đồng cần history mới trước khi mở nghiệp vụ đó.

Toàn kỳ là `[startInclusive,endExclusive)`, boundary từng bucket tạo bằng ZoneId và phép cộng lịch, không lấy timezone browser/JVM mặc định. Timestamp SQL được bind UTC text 6 chữ số theo convention JDBC `serverTimezone=UTC` hiện có; không đổi session/global DB timezone. SQL không phụ thuộc MySQL timezone tables.

Bốn SELECT/response: ba aggregation GROUP BY có range predicate, một kiểm thiếu mốc. Nếu IANA offset đổi trong kỳ thì dùng derived bucket boundaries cùng một SELECT/metric. Không truy vấn từng bucket, không đọc text/user/private chat, không migration hoặc cập nhật dữ liệu từ endpoint.

Ba metric không trừ trực tiếp thành backlog: report được xử lý trong kỳ có thể được tạo từ kỳ trước. KPI PENDING hiện có vẫn hiển thị riêng, không đổi công thức.
