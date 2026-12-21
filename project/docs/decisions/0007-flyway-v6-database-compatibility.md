# 0007 — Khôi phục V6 trên MariaDB cục bộ

Ngày 11/11/2026. Database `cirvia` cổng 3306 thực tế là MariaDB 10.11.16, dù dùng MySQL JDBC driver. V6 dùng `DROP CHECK` chỉ chạy trên MySQL; lần chạy thất bại để lại history `success=0`, khiến các lần khởi động tiếp theo dừng ở Flyway validate. Schema vẫn ở V5, constraint cũ còn nguyên, chưa có friendship records.

Giữ MySQL là database chính thức. Hỗ trợ MariaDB đã có trên máy cho phát triển bằng cách chọn SQL V6 theo metadata server, không theo JDBC URL. Chuyển nguyên byte V6 MySQL sang `db/vendor/mysql/`; bổ sung bản MariaDB dùng `DROP CONSTRAINT` tại `db/vendor/mariadb/`. V1–V5 và checksum/script/version của V6 MySQL giữ nguyên. Spring Flyway customizer bổ sung đúng một vendor location khi dùng location mặc định `classpath:db/migration`; locations tùy chỉnh của người vận hành được giữ nguyên. Khi Flyway bị tắt, không truy cập database để chọn dialect.

Không tự repair trong startup, không tắt validate, không xóa bảng/database. Với database đã lỗi: backup schema + data trước, xác minh chỉ V6 failed và schema vẫn đúng V5, thử phục hồi bản sao rồi mới dùng Flyway repair một lần trên database cục bộ bị lỗi. Repair không thay business records. Sau đó chạy migration đúng vendor và kiểm tra health, history, checksum V1–V5, dữ liệu trước/sau. Database MySQL đã có V6 phải validate và migrate no-op được.

Phạm vi: cấu hình Flyway, resource V6 theo vendor, regression test và hướng dẫn phục hồi. Không đổi API, auth, Flutter, dependency hay nghiệp vụ friends. Không sửa nội dung migration đã áp dụng. Build tăng dần có thể giữ resource V6 ở đường dẫn cũ: xóa riêng file output cũ, không chạy Maven clean vì target hiện chứa database kiểm thử cục bộ.

Kiểm chứng: chọn vendor bằng metadata kể cả MySQL driver nối MariaDB; fresh database và failed-V6 restore trên MariaDB; database MySQL có V6 sẵn vẫn validate; toàn bộ backend regression trên cả hai server nếu khả dụng. Báo cáo chi tiết trong `project/docs/reports/FIX-FLYWAY-V6-IMPLEMENTATION.md`.
