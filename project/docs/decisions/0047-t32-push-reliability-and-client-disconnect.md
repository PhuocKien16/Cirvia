# 0047 — T32: push Android, counter và client disconnect

Ngày: 21/11/2026 (UTC+07). Được phê duyệt bởi yêu cầu T32 và `Cirvia_T32_AUTO_FULL_QA_FCM_4_EVENTS_APK_FIX_FINAL.md`; yêu cầu mới thay giới hạn dừng trước T32/không build của prompt T31.10 cũ.

## Quyết định và tác động

- Giữ MySQL, JWT/session, Flutter, Vue và outbox V20. Không thêm endpoint, public DTO, bảng hay migration; không sửa migration đã áp dụng.
- `registered_at` trong registry là thời điểm bắt đầu ownership/generation. Heartbeat cùng token/user/session giữ mốc đó; refresh, chuyển tài khoản hoặc bật lại vẫn đổi generation và mốc để không backfill sự kiện của chủ cũ.
- Bind riêng timestamp của push bằng UTC text có đúng 6 chữ số thập phân, đọc bằng UTC calendar. Probe read-only xác nhận Connector/J 8.3.0 trên server `5.5.5-10.11.16-MariaDB` báo `serverSupportsFracSecs=false` và cắt phần lẻ khi bind `Timestamp`, dù cột TIMESTAMP(6) hỗ trợ. UTC text giữ microsecond, không cần đổi driver hoặc schema; đồng thời tránh làm tròn delivery mới vào tương lai.
- Android có channel `cirvia_activity`, IMPORTANCE_HIGH, lock-screen PRIVATE. Admin SDK gửi notification+data, HIGH, channel tương ứng, sound mặc định, event tag ổn định. Foreground tiếp tục chỉ refresh in-app; không tạo banner local trùng.
- Bản Android có Firebase config tự thử khởi tạo khi chạy thông thường; `FCM_ENABLED=false` vẫn tắt rõ ràng, mock mode không khởi tạo. Không tự đăng ký token trước opt-in/permission. Thiết bị chưa từng chọn được giải thích và hỏi một lần sau đăng nhập; lựa chọn tắt trước đó được giữ.
- Sau PUT token, dùng GET `/push/status` hiện có để phân biệt đăng ký thiết bị với máy chủ đã cấu hình gửi. Không coi trạng thái này là bằng chứng nhận Android.
- Tap friend request dùng `/friend-requests`; post/chat/decision vẫn resolve bằng REST hiện có rồi kiểm quyền. Appeal chi tiết vẫn qua decision của chính chủ, hiển thị trạng thái/lý do đã duyệt theo API.
- `FriendNotificationController.loadCount` đợi cả friend và content/activity counters, tránh trả về khi badge tổng còn null. Không cộng Chat unread vào system badge.
- `ClientDisconnectResolver` chạy trước advice; chỉ xử lý disconnect transport đã nhận diện. Với `AsyncRequestNotUsableException`, phải có nguyên nhân transport phù hợp; lỗi IO/storage/async khác vẫn tới xử lý lỗi hiện có. Không ghi thêm response vào stream đã đóng.
- Log FCM chỉ chứa mã trạng thái, event/kind/attempt; đăng ký chỉ log owner và 12 ký tự fingerprint SHA-256 sau commit. Không log raw token, credential path/JSON, provider response body, chat hay URL media.
- Giới hạn Gradle heap 2 GiB và hai worker, dựa trên D8 heap exhaustion đã thấy trong daemon log. Đây không tự chứng minh nguyên nhân của lỗi packageDebug cũ; kết quả packaging nằm trong báo cáo T32.

## Kiểm chứng và phục hồi

Test H2 và DB MariaDB fixture riêng kiểm bốn producer, recipient, idempotence, rollback, heartbeat, generation và gateway mock. Flutter kiểm opt-in/denied/switch/tap/counters. Test converter mô phỏng socket bị hủy và response tiếp theo; không thay bằng tuyên bố đã cancel trên emulator thật.

Một build Debug x86_64 dùng cache hiện có, không clean; watchdog ngừng nếu E: dưới 1 GiB hoặc quá 15 phút. Không release/publish. Chi tiết thực tế và blockers: [T32_ROOT_CAUSE_AND_FIXES.md](../../../docs/testing/T32_ROOT_CAUSE_AND_FIXES.md).

Rollback source không cần rollback DB. Nếu bỏ channel mới, Android vẫn giữ channel đã tạo theo vòng đời hệ thống; không xóa hoặc tự bật lại channel người dùng đã tắt. Không thu hồi được push provider đã chấp nhận trước logout; preview chung và kiểm quyền khi tap tiếp tục bảo vệ dữ liệu.
