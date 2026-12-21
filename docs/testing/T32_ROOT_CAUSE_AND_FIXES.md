# T32 — Nguyên nhân, bản sửa và giới hạn

Ngày: **21/11/2026 (UTC+07)**. Phạm vi theo `Cirvia_T32_AUTO_FULL_QA_FCM_4_EVENTS_APK_FIX_FINAL.md` và phê duyệt trong hội thoại. Giữ mọi thay đổi có sẵn. **Bốn nhóm FCM bắt buộc đã LIVE_PASS trên Android**, gồm chat hai chiều và ACCEPT/REJECT riêng. Xem [bằng chứng từng ca](evidence/t32/live-fcm-status.json); các giới hạn QA mở rộng nằm trong báo cáo bàn giao.

## A. Backend client abort

Stack trace được cung cấp xác nhận `AsyncRequestNotUsableException` bọc `ClientAbortException` khi ghi byte response. Nó không xác định URI, media size, memory pressure hoặc JWT là nguyên nhân. Source hiện tại dùng `Resource` cho Chat/Story/media, có content length/type, no-store và kiểm quyền; không có bằng chứng cần đổi các hợp đồng đó.

Lỗi xử lý cục bộ: generic advice có thể log ERROR rồi thử ghi JSON lỗi vào stream đã hỏng. Thêm `ClientDisconnectResolver` ưu tiên cao để dừng việc ghi tiếp với disconnect được nhận diện. Riêng async phải có transport cause; IO/storage/async không nhận diện tiếp tục báo lỗi. Log DEBUG chỉ dùng method/route template, không URI thực/query/token.

Test mô phỏng converter byte-array bị `ClientAbortException`, giữ nguyên response đã commit, response tiếp theo hoạt động, và không nuốt lỗi storage/async khác. Lượt tiếp tục đã chạy **HTTP/TCP thật** trong DB QA: ảnh 3.147.775 bytes, GET/HEAD 200, Range 206, anonymous 404; client gửi TCP reset sau response headers, health tiếp theo 200 và Range tiếp theo 206. [Bằng chứng](evidence/t32/live-client-abort.json). Chưa cancel bằng thao tác Android; không kết luận mọi lỗi IO đều vô hại.

## B. packageDebug

Daemon log đã có lỗi packageDebug lúc 16:14 nhưng không có nested cause, nên chưa thể quy lỗi đó cho Firebase/disk. Cùng log có D8 `OutOfMemoryError: Java heap space`; daemon dùng heap mặc định 512 MiB. APK trước T32 thực tế đã chứa Firebase Messaging (khác APK trong báo cáo cũ), ba ABI, 167312547 bytes; không dùng báo cáo cũ làm bằng chứng cho artifact hiện tại.

Preflight: E: khoảng 4,71 GiB; APK mở read/write được, không thấy lock/read-only tại thời điểm kiểm. Giữ package ID và dependencies, tăng heap Gradle tối đa 2 GiB, hai worker. Chạy **một** build Debug x86_64 cho các AVD, verbose bật `--full-stacktrace --info`; không clean/xóa build hoặc chuyển cache. Watchdog giới hạn 15 phút và E: tối thiểu 1 GiB.

Kết quả: **PASS** trong một lần build, 90,4 giây; `:app:packageDebug` thực sự chạy thành công. E: từ 4,708 xuống khoảng 4,638 GiB. APK 167312547 bytes, ZIP hợp lệ, có source T32/channel/Firebase; flags target x64 nhưng artifact còn ba ABI. Chi tiết hash trong [release readiness](T32_RELEASE_READINESS.md). Không suy đoán nguyên nhân lỗi package cũ từ việc build mới thành công.

## C. Bốn luồng FCM không nhận push

| Bằng chứng hiện tại | Kết luận |
|---|---|
| `google-services.json` tồn tại, project `cirvia-a8f59`, package khớp | Android config đã được chủ dự án bổ sung; không còn dùng blocker JSON thiếu của lượt cũ |
| Backend local enabled=true nhưng project ID là placeholder, credentials path không tồn tại | Gateway không thể gửi thật. Đã sửa riêng project ID local cho khớp Android; chưa tạo/tìm bừa credentials |
| Read-only DB: V20 thành công; 3 push_events, 0 device tokens, 0 deliveries | Có event đã lưu, chưa có thiết bị đích. Không INSERT token/thông báo giả vào DB chính |
| Flutter mặc định `FCM_ENABLED=false`, opt-in chỉ nằm trong Settings | Lệnh chạy thông thường có thể tắt platform dù JSON đúng; người chưa opt-in không có token |
| Đăng ký cùng token/session luôn dời `registered_at`; expand chỉ chọn mốc <= event time | Race có thể bỏ event đang chờ sau app resume/token heartbeat |
| TIMESTAMP(6) làm tròn nanosecond nhưng điều kiện due dùng parameter chưa truncate | Delivery mới có thể chưa được claim trong cùng tick; test Chat đã tái hiện PENDING/attempts=0 |
| Probe Connector/J 8.3.0 → MariaDB 10.11: `serverSupportsFracSecs=false`; cùng input `.123456` bị Timestamp binding đổi thành whole second, string binding giữ nguyên | Test SQL đầu fail 3/31 ở no-backfill và rollback do mất thứ tự trong cùng giây; không dùng H2 PASS thay kết quả này |
| adb thấy 5556 offline, không có 5554; reconnect offline xong không có device online | Chưa thể cài APK, cấp quyền, quan sát OS notification hoặc tap thật |

Các dòng credentials/device ở trên là **lượt kiểm ban đầu**, đã được giải quyết trong lượt tiếp tục. Chủ dự án chỉ định file service-account ngoài repo; chỉ đọc đúng file được phép và cập nhật đường dẫn trong cấu hình local đã ignore. Google FCM validate-only chấp nhận, sau đó các send cho sự kiện Cirvia thật cũng được chấp nhận. Không tạo key, đổi IAM hoặc sao chép JSON vào repo.

Đã cài cùng APK trên `Phone`/5554 và `Pixel_10_Pro_XL`/5556 bằng `adb install -r`, không wipe; hash APK cài thực tế trên cả hai khớp artifact T32. Hai token SDK có fingerprint `f9c81e8d6e62` (A) và `eda06a229b0d` (B), permission Android được cấp, channel `cirvia_activity` importance=4. Nhận card/tap được quan sát thật cho event 1 FRIEND, 3 POST_REACTION, 4 CHAT A→B, 6 ACCEPT, 8 REJECT và 12 CHAT B→A. Source kích hoạt qua REST có xác thực của fixture A/B/Admin; máy nhận và tap dùng UI Android thật. Các AVD được kiểm lần lượt do RAM/ANR khi chạy đồng thời.

Toàn bộ dữ liệu thử mới nằm trong schema riêng `cirvia_t32_emulator_20261121_001`; chạy đủ V1–V20 vào schema mới, không sửa migration. DB chính read-only trước/sau vẫn V20, 0 token, 3 event, 0 delivery. Không tạo thông báo hoặc token giả trong DB chính.

Sửa source:

- Giữ mốc đăng ký cùng identity, đổi mốc khi generation/owner/session/token thay đổi; không backfill account cũ. Test trước sửa **FAIL 1/1**, sau sửa kiểm delivery và recipient.
- Bind timestamps push bằng UTC text chính xác 6 chữ số và đọc bằng UTC calendar. Giữ assertion Chat retry/persistence và ownership/rollback; retry fixture dùng thời điểm quá hạn cố định để không phụ thuộc timezone JVM. Không nới invocation count hoặc trạng thái mong đợi.
- Khởi tạo Firebase mặc định khi có config, bỏ qua mock mode, opt-in một lần sau login và tôn trọng opt-out. Permission denied không lấy/đăng ký token.
- Tạo channel Android HIGH/PRIVATE; gửi HIGH notification+data với channel/icon/sound/tag rõ. Foreground chỉ refresh inbox/counter, không double banner.
- Settings phân biệt token đã đăng ký và máy chủ chưa cấu hình gửi bằng endpoint status hiện có. Tap Friends tới request list; các target khác vẫn resolve server.
- Log readiness/send/delivery đã làm sạch; fingerprint token chỉ 12 ký tự sau commit. Giữ bounded retry, invalidation đúng generation và transaction nguồn độc lập FCM.

Producer của cả bốn loại đã tồn tại; không tạo hệ notification thứ hai. Bổ sung test gọi **REST/domain producer thật với gateway mock** cho friend, reaction, chat hai chiều, ACCEPT và REJECT; kiểm self/sender/unrelated exclusion, dedup, rollback, restore và inbox độc lập gateway. Trace từng tầng nằm trong [runbook hai emulator](T32_FCM_TWO_EMULATOR_E2E.md).

Source cuối sau UTC wire-time fix đã đạt **31/31 H2 và 31/31 MariaDB**, không skip. Probe read-only xác nhận capability driver false và việc cắt fractional seconds; encoder chính thức cũng có nhánh truncate khi không hỗ trợ: [Connector/J 8.3.0 AbstractValueEncoder](https://github.com/mysql/mysql-connector-j/blob/8.3.0/src/main/protocol-impl/java/com/mysql/cj/protocol/a/AbstractValueEncoder.java). Các suite này là MOCKED FCM; bằng chứng Android thật của lượt tiếp tục được ghi riêng, không đổi kết quả lịch sử thành live.

## Hồi quy khác trong T32

- `FriendNotificationController.loadCount` không đợi content/activity count, khiến badge tổng còn null sau await/đổi tài khoản. Đã sửa để đợi các nguồn; giữ Chat count tách biệt.
- Test account cache thiếu hai response counter đã có trong hợp đồng; bổ sung fixture test, không fake dữ liệu production. Test Settings tap text bị AppBar che: scroll full tile vào giữa, đợi animation rồi kiểm hit-test trước tap, giữ nguyên assertion route.
- Queue AI thiếu placeholder mặc định khi value rỗng; thêm nhãn tiếng Việt. Risk Score vẫn tắt, không chỉnh policy/threshold AI để vừa bộ mẫu.
- Source Reports hiện đã dùng `ReportSourcePolicy` cho nested snippet; thêm assertion deleted/parent-deleted để bảo vệ phát hiện PRE-T32. Không nhận công sửa source đã có sẵn.

## File và bằng chứng

[T32_CHANGED_FILES.json](T32_CHANGED_FILES.json) liệt kê thay đổi của lượt này so baseline, không phải toàn bộ working tree. `backend/.env.local` là thay đổi local đã ignore: project ID và đường dẫn credentials bên ngoài do chủ dự án chỉ định, không đưa vào Git. Lượt tiếp tục không cần sửa production source hoặc build APK lần hai.

Chi tiết kiểm thử/lỗi lượt đầu: [T32_TEST_CASES.md](T32_TEST_CASES.md). Quyết định API/schema/privacy: [ADR 0047](../../project/docs/decisions/0047-t32-push-reliability-and-client-disconnect.md). Không sửa migration, rules, snapshots guard, dependency/lockfile, không commit/push/T33.
