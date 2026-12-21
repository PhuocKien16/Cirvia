# Dashboard Activity Analytics — kết quả triển khai

Ngày 22/11/2026 (UTC+07). **Dashboard DONE / LIVE_PASS cho đúng ba chế độ Ngày / Tháng / Năm.** Không triển khai Tùy chỉnh theo phần chốt mới nhất. **Full Backend regression chưa PASS** vì lỗi concurrency ở auth; không đổi kết quả đó thành PASS từ các lượt kiểm riêng. Không bắt đầu T33.

## Hành vi đã hoàn thiện

Activity card cũ là placeholder, hai nút 7/30 ngày disabled và chưa có endpoint time-series. Đã thay đúng vùng card bằng cột nhóm: Bài viết mới (blue), Báo cáo mới (amber), Báo cáo đã xử lý (green). Giữ grid, bốn KPI, hai donut, recent reports, sidebar/header/router/auth và mobile/FCM. Không thêm chart dependency.

- Ngày: chọn ngày cụ thể, mặc định hôm nay giờ VN, 24 cột giờ trong lịch hiện tại.
- Tháng: chọn tháng/năm, 28–31 bucket theo ngày, có leap year.
- Năm: chọn năm, 12 bucket tháng; năm tương lai trả zero thật.
- Đổi mode/ngày gọi API không reload trang, nhớ lựa chọn từng mode trong store; response cũ bị loại khi filter/session đổi.
- Zero vẫn có trục/bucket; loading/error/retry xóa bar cũ; tooltip theo ngày/giờ/tháng có đủ ba metric, keyboard focus, trục integer từ 0. Màn hình nhỏ scroll ngang riêng vùng plot, không làm tràn trang.

Backend dev **đã nạp lại và đang chạy tại 8888**, Vite hiện có giữ tại 5173. Dùng lại Run Configuration/working directory đã kiểm; seed tắt riêng lần khởi động này, không sửa cấu hình lưu. Chrome QA riêng đã logout/đóng. FCM schemaReady/deliveryConfigured đều true trước/sau reload; đây là kiểm bảo toàn cấu hình, không thay bằng chứng nhận OS push của T32.

## API và SQL

`GET /api/v1/admin/dashboard/activity?mode=MONTH&period=2026-11`, ADMIN JWT/session thật. [Hợp đồng](../../project/contracts/dashboard-activity.md), [ADR 0048](../../project/docs/decisions/0048-dashboard-activity-analytics.md). Unknown/duplicate params, CUSTOM, date/month/year sai → 400; anonymous/USER bị chặn.

posts.created_at đếm mọi row còn lưu, gồm hidden/soft deleted; reports.created_at đếm báo cáo mới. Chỉ **RESOLVED/DISMISSED** tính đã xử lý theo reviewed_at final; REVIEWED còn là bước trung gian. Không dùng updated_at, không join nhân row, không đếm lại lượt review. Nếu final row thiếu reviewed_at và có thể thuộc kỳ, riêng resolvedReports trả null/unavailable kèm cảnh báo thay vì số 0 giả.

ZoneId Asia/Ho_Chi_Minh tạo boundary UTC nửa mở `[start,end)`. Bind UTC text sáu chữ số theo convention JDBC hiện có, không đổi DB session/global timezone. Kỳ offset cố định dùng EXTRACT/TIMESTAMPADD + GROUP BY; kỳ có IANA transition dùng derived bucket boundaries. Luôn bốn SELECT/response, không query từng bucket. Repeatable-read giữ snapshot giữa các metric.

Index đã kiểm: posts.created_at, reports.created_at, reports.state có sẵn; reviewed_at chưa có index riêng. Không cần ALTER/migration cho dữ liệu hiện tại; cần đo thêm/index mới nếu volume tăng. Runtime local là **MariaDB 10.11.16 qua MySQL Connector/J**, không tuyên bố đã nghiệm thu Oracle MySQL 8.

## Kiểm chứng thực tế

| Kiểm tra | Kết quả |
|---|---|
| Dashboard unit + HTTP/H2 + report workflow | 19/19 PASS: fixed clock/00:00 VN/half-open/microsecond/Feb 28–29/Dec→Jan/historical offset/future/zero/hidden/delete/final timestamps/IDOR/filter validation |
| Lượt kiểm source cuối kèm PasswordChange | 30 PASS, 0 fail/error/skip; gồm 11 ca password, lỗi concurrency lượt full đầu không tái hiện khi chạy riêng |
| Backend full lần đầu | 459 tổng, 440 PASS, 1 FAIL, 18 SKIPPED; PasswordChange concurrent old password assertion |
| Backend full xác nhận source cuối | 459 tổng, 440 PASS, 1 FAIL, 0 error, 18 SKIPPED; EmailOtpRegistration concurrent registration trả 500 thay 202 |
| OTP concurrency chạy riêng | 1/1 PASS, exit 0; giữ nguyên FAIL của full suite, không sửa test hoặc auth |
| Web Admin | 133/133 PASS, 13 files; thêm 14 ca query/calendar/race/session/render/tooltip/zero/error |
| Typecheck / production build | PASS, exit 0/0; giữ warning chunk >500 kB, không nâng limit/đổi rule |
| DB chỉ đọc | Ba mode khớp SQL GROUP BY đối chiếu, 14 posts/3 reports; không row terminal thiếu review time |
| HTTP main 8888 | Ba mode khớp từng bucket với SQL và timestamps của API nguồn; ngày có dữ liệu và future 2099 zero; anonymous 403/CUSTOM 400 |
| Browser main 5173 → 8888 | LIVE_PASS: 24/30/12 bucket, data thật, period change/no reload, zero, all-metric tooltip keyboard, offline/retry, responsive 390px; 0 uncaught JS exception |
| Bảo toàn | Auth/FCM/mobile/migrations/packages/router/global theme/sidebar giữ hash baseline; không fixture main DB hoặc Android build |

[Summary](evidence/dashboard-activity/summary.json), [Backend full cuối](evidence/dashboard-activity/backend-full-final.json), [targeted](evidence/dashboard-activity/backend-targeted.json), [HTTP](evidence/dashboard-activity/http-live.json), [SQL](evidence/dashboard-activity/database-read-only.json), [browser](evidence/dashboard-activity/browser-live.json).

Full suite có lỗi auth khác nhau ở hai lượt, trong các file không bị sửa; nguyên nhân chưa kết luận. Không sửa auth/business rule hoặc nới assertion ngoài phạm vi Dashboard để làm suite xanh. [OTP chạy riêng](evidence/dashboard-activity/backend-otp-isolated.json) PASS, không đổi FAIL full hồi tố. 18 ca skip được ghi đúng tên trong JSON; các native media/vendor tests không được cộng thành PASS.

Credential USER mặc định local không đăng nhập được: không thử đoán/thay password hay tạo user thật. USER 403 đã kiểm trên H2 fixture; live HTTP dùng ADMIN hiện có và anonymous. Chỉ login/logout thông thường tạo/revoke phiên test; analytics không ghi metric/source data.

## Ảnh và giới hạn UI

[Ngày zero hôm nay](evidence/dashboard-activity/chart-day.png), [ngày có dữ liệu](evidence/dashboard-activity/chart-day-data.png), [Tháng](evidence/dashboard-activity/chart-month.png), [Năm](evidence/dashboard-activity/chart-year.png), [tooltip](evidence/dashboard-activity/chart-tooltip.png), [future zero](evidence/dashboard-activity/chart-future-zero.png), [offline](evidence/dashboard-activity/chart-offline.png), [màn hình hẹp](evidence/dashboard-activity/chart-mobile.png).

Web Admin có sẵn `darkModeSelector:false` và light palette; giữ nguyên theo chốt không redesign. [Ảnh OS dark preference](evidence/dashboard-activity/chart-dark-preference.png) kiểm chart vẫn rõ với thiết lập hệ thống tối, **không phải nghiệm thu một dark toggle Web mới**. Mobile Light/Dark không bị sửa. Harness headless đã bật focus và đợi transition sidebar có sẵn kết thúc trước chụp; không sửa sidebar để vượt kiểm tra.

## Ghi chú bảo vệ đồ án

Ba chỉ số phản ánh nguồn nội dung mới, lượng báo cáo cần xem xét và số báo cáo kết thúc xử lý. Báo cáo là phản ánh cần xác minh, không đồng nghĩa vi phạm. Báo cáo xử lý trong kỳ có thể được tạo từ kỳ trước, vì vậy “báo cáo mới trừ báo cáo đã xử lý” không phải backlog; KPI PENDING hiện có biểu diễn phần chờ riêng.

File thay đổi và kiểm tra bảo toàn: [manifest](DASHBOARD_ACTIVITY_CHANGED_FILES.json). Không commit/push/deploy, không xóa dữ liệu hoặc sửa applied Flyway, không bắt đầu T33.
