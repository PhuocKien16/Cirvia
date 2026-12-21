# 0011 — Sửa dialect Hibernate khi kết bạn trên MariaDB cục bộ

Ngày 13/11/2026. Báo lỗi thực tế: bấm Kết bạn nhận SQL error tại `user_blocks ... for share`.

## Nguyên nhân đã xác nhận

- `SELECT VERSION(), @@port` qua connection read-only: server cổng 3306 là **10.11.16-MariaDB**. Không đổi dữ liệu database `cirvia`.
- `application.yml` cố định `org.hibernate.dialect.MySQLDialect`. `UserBlockRepository.currentBetween` dùng PESSIMISTIC_READ để tránh snapshot cũ khi thao tác sau block. Dialect MySQL sinh `FOR SHARE`, không hợp lệ trên server MariaDB này.
- Flyway đã chọn vendor migration đúng từ metadata, nhưng lựa chọn đó độc lập với dialect Hibernate; sửa V6 trước đây không tự sửa câu SQL runtime. Các lượt Task 11/12 gần nhất kiểm thử MySQL riêng, chưa bắt lỗi MariaDB ở truy vấn khóa mới.
- `GlobalExceptionHandler.handleGenericException` trả `ex.getMessage()` làm SQL nội bộ hiện trên Flutter.

## Thay đổi

- Bỏ dialect MySQL cố định khỏi config mặc định. `HibernateDialectConfiguration` dùng HibernatePropertiesCustomizer: khi không có dialect explicit, đọc cả product name/version, chọn MariaDBDialect nếu server version báo MariaDB dù MySQL Connector/J báo product MySQL. Server MySQL/H2 còn lại do Hibernate nhận diện bình thường. Đóng connection; lỗi metadata làm startup thất bại rõ ràng, không đoán vendor.
- Giữ override explicit của người vận hành và profile test; hướng dẫn bỏ override MySQL sai trên MariaDB trong RUN_GUIDE_WINDOWS. Không đổi driver/dependency hoặc hệ quản trị chính thức (MySQL).
- Giữ nguyên khóa đọc, transaction, user lock order và block/friendship policy. Không thay `PESSIMISTIC_READ` bằng truy vấn không khóa để tránh lỗi cú pháp.
- Lỗi 500 vẫn code INTERNAL_SERVER_ERROR, trả thông báo Việt chung; stack trace ghi backend log. Lỗi nghiệp vụ 400/403/404/409 giữ thông báo hiện có.
- Không sửa Flutter, OpenAPI, auth, router, schema, migration hoặc database chính. Không dừng backend/MariaDB do người dùng đang chạy; cần Stop/Run lại backend trong IDE để nạp bản sửa.

## Kiểm chứng

- Unit tests metadata MariaDB qua MySQL driver, nhận diện MySQL bình thường, giữ dialect explicit, lỗi connection; HTTP test không rò SQL/JDBC/MariaDB vào JSON lỗi 500.
- Integration test kiểm tra dialect thực tế trong EntityManagerFactory và chạy chính `currentBetween` với khóa trong transaction, bắt lỗi cú pháp giống trường hợp bấm Kết bạn.
- Full suite dùng database mới riêng trên MariaDB 3306 và MySQL 3308; Flyway bật, Hibernate validate, dialect override rỗng để kiểm tra lựa chọn tự động. Không dùng `cirvia` làm database test.
- Unit run riêng `HibernateDialectConfigurationTest,GlobalExceptionHandlerTest`: **5/5 PASS**.
- Full Maven test trên MariaDB 10.11.16 (`cirvia_fix_dialect_maria_20261113`): **55/55 PASS**, 0 failure/error/skipped. Log xác nhận `lock in share mode`; Flyway V1–V8 success, dữ liệu test có 52 notification rows/26 read rows.
- Full Maven test trên MySQL 8.4.13 (`cirvia_fix_dialect_mysql_20261113`): **55/55 PASS**, 0 failure/error/skipped. Log xác nhận `for share` hợp lệ trên MySQL. Test integration kiểm tra actual dialect trên cả hai server, không chỉ mock metadata.
- `git diff --check` và `scripts/check_structure.ps1`: PASS. Không chạy lại Flutter/APK vì không sửa client; chưa restart backend đang chạy trong IDE của người dùng.

Maven 3.9.9 cài sẵn, `-o -q test -Dspring.test.mockmvc.print=NONE`. Full DB tests override URL tới đúng database riêng, MySQL Connector/J, root test, `spring.jpa.hibernate.ddl-auto=validate`, `spring.flyway.enabled=true`, `spring.jpa.properties.hibernate.dialect=` (rỗng để kiểm tra tự chọn, thay H2Dialect của profile test). Không chạy `clean` vì target chứa dữ liệu test cần giữ.

Logs/XML: `backend/target/fix-dialect-unit.log`, `fix-dialect-mariadb-tests.log`, `fix-dialect-mysql-tests.log`, `fix-dialect-mariadb-reports`, `fix-dialect-mysql-reports`, tổng `fix-dialect-summary.json`. Đã dừng MySQL riêng 3308 do lượt này khởi chạy; giữ dữ liệu test và giữ nguyên MariaDB 3306/backend của người dùng. Không có migration mới hoặc thao tác repair/reset.

File thay đổi: `backend/src/main/resources/application.yml`, `common/config/HibernateDialectConfiguration.java` (mới), `common/exception/GlobalExceptionHandler.java`; ba test mới `HibernateDialectConfigurationTest`, `HibernateDialectIntegrationTest`, `GlobalExceptionHandlerTest`; RUN_GUIDE_WINDOWS và quyết định này. Giữ nguyên workspace dirty từ các task trước, không stage/commit/push.
