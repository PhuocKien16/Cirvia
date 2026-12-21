# Sửa lỗi khởi động do Flyway V6

Ngày 11/11/2026. Đã xử lý nội dung log trong `project/prompts/fix.md` và khôi phục database cục bộ `cirvia`.

## Nguyên nhân và kết quả

Lỗi gốc là `Detected failed migration to version 6`, các lỗi Tomcat/JWT/JPA phía trên phát sinh do Flyway chặn tạo EntityManagerFactory. Server tại `127.0.0.1:3306` là **MariaDB 10.11.16**, dù dùng MySQL Connector/J. SQL V6 dùng `DROP CHECK`, trong khi MariaDB yêu cầu `DROP CONSTRAINT`. Schema thực tế còn nguyên V5: constraint `chk_friendship_status` vẫn tồn tại và friendships có 0 bản ghi. History V6 cũ có `success=0`, checksum `-863357955`.

Đã bổ sung chọn resource V6 theo metadata server và repair có kiểm tra một lần trên database bị lỗi. Hiện V1–V6 đều `success=1`, không còn migration thất bại. Backend thật khởi động với `cirvia`, Hibernate `ddl-auto=validate`, Flyway bật và seeding tắt; HTTP `GET http://127.0.0.1:18080/api/v1/health` trả 200 với `{"status":"UP","application":"Cirvia"}`. Cổng 18080 chỉ dùng xác minh, không đổi port cấu hình ứng dụng.

## Thay đổi file

- Thêm `backend/src/main/java/vn/cirvia/common/config/FlywayMigrationConfiguration.java`: khi Flyway bật và dùng location chung, đọc metadata của datasource mà Flyway sử dụng, bổ sung đúng vendor location. Nhận diện MariaDB từ version ngay cả khi driver báo product là MySQL; đóng connection sau kiểm tra. Locations tùy chỉnh hoàn toàn được giữ nguyên; không có repair tự động.
- Chuyển `backend/src/main/resources/db/migration/V6__allow_removed_friendship_status.sql` sang `backend/src/main/resources/db/vendor/mysql/V6__allow_removed_friendship_status.sql` **nguyên byte**, không sửa SQL đã chạy trên MySQL. SHA-256 trước/sau đều `08EC670059B0EDB09CC32C98E0DE3F12012393BFA3021A173B2EF4060C1FF068`; Flyway checksum vẫn `-863357955`.
- Thêm `backend/src/main/resources/db/vendor/mariadb/V6__allow_removed_friendship_status.sql`: cùng thay đổi CHECK cho REMOVED, dùng cú pháp MariaDB; checksum riêng `-93083085`.
- Cập nhật `backend/src/main/resources/db/migration/README.md` và `project/docs/RUN_GUIDE_WINDOWS.md`: cách chọn vendor, phục hồi failed V6 và xử lý resource output cũ khi build tăng dần.
- Thêm `backend/src/test/java/vn/cirvia/common/config/FlywayMigrationConfigurationTest.java`: 3 regression tests cho MariaDB qua MySQL driver/đóng connection, location MySQL và custom locations không truy cập database.
- Cập nhật `backend/src/test/java/vn/cirvia/friends/FriendRequestIntegrationTest.java` và `FriendsManagementIntegrationTest.java`: kiểm tra vi phạm CHECK trên cả hai server với mã lỗi thực tế MySQL 3819/MariaDB 4025; giữ kiểm tra canonical pair, unique/FK, status và responded_at.
- Thêm quyết định `project/docs/decisions/0007-flyway-v6-database-compatibility.md` trước thay đổi, và báo cáo này.

V1–V5, API, auth, Flutter, dependencies, lockfiles, CI và guard không đổi trong lần sửa này. Những thay đổi khác đang có trong workspace được giữ nguyên.

## Phục hồi database và bảo toàn dữ liệu

1. Sao lưu đầy đủ schema/data bằng mysqldump `--single-transaction --routines --events --triggers`; giữ backup tại `backend/target/fix-v6-before.sql` (ignored, chứa dữ liệu cục bộ, không đưa vào Git).
2. Phục hồi backup sang database mới `cirvia_fix_v6_restore_20261111`. Công cụ Java một lần tại `backend/target/FixV6Recovery.java` kiểm tra đúng server MariaDB, đúng một failed V6 nguyên bản, không có failed migration khác, đủ bốn CHECK của V5, chưa có V6 CHECK, friendships rỗng; Flyway validation chỉ được báo một lỗi `FAILED_VERSIONED_MIGRATION` cho V6. Có sai khác khác sẽ dừng trước repair.
3. Thử `repair → migrate → validate → migrate` trên bản sao: V6 áp dụng đúng một lần, lần migrate kế tiếp no-op; V1–V5 giữ nguyên checksum.
4. Chạy cùng quy trình có kiểm tra trên `cirvia` sau khi bản sao thành công. Không xóa bảng/database hoặc sửa bản ghi nghiệp vụ. Không tắt validation, không repair trong startup.
5. Dump riêng dữ liệu tất cả bảng nghiệp vụ (loại history) trước sửa, sau sửa và sau khởi động/health. Cả ba có SHA-256 `FD4BB7B8187CFA829421F02203A6F4EE1CDF91DB689586228F38A27D1DDFFD66`: dữ liệu không thay đổi.

History hiện tại:

| Version | Checksum | Success |
|---|---:|---:|
| 1 | 332768665 | 1 |
| 2 | -77148737 | 1 |
| 3 | -1208522326 | 1 |
| 4 | -1420961275 | 1 |
| 5 | 1786841266 | 1 |
| 6 (MariaDB) | -93083085 | 1 |

MySQL 8.4.13 kiểm thử chạy riêng trên 3308. Database `cirvia_friends10_verify_20261111` đã có V6 MySQL từ Task 10 vẫn validate cả 6 migration và migrate no-op; không repair hoặc sửa checksum của database này.

## Kiểm tra thực sự đã chạy

| Kiểm tra | Kết quả |
|---|---|
| Full Maven test trên MariaDB 10.11.16, DB mới `cirvia_fix_v6_tests_20261111`, Flyway bật/ddl-auto=validate | **33/33 pass**, 0 failures/errors/skipped |
| Full Maven package trên MySQL 8.4.13, DB mới `cirvia_fix_v6_mysql_20261111`, Flyway bật/ddl-auto=validate | **33/33 pass**, jar build thành công |
| Full Maven test cấu hình H2 mặc định/Flyway tắt | **31 pass, 2 skipped**, tổng 33; 0 failures/errors. Hai test constraint SQL dành riêng MySQL/MariaDB |
| Phục hồi bản sao failed V6, rồi database `cirvia` | PASS, chỉ áp dụng V6; history không còn failure |
| Database MySQL đã có V6, checksum cũ | PASS validate + migrate no-op |
| Khởi động Spring Boot với `cirvia` đã sửa và health HTTP | PASS, 200/UP, không seed user |
| Dữ liệu nghiệp vụ trước/sau/khởi động | SHA-256 khớp hoàn toàn |
| JAR resource inspection | Chỉ hai V6 ở vendor directories, không còn V6 ở common location; có configuration mới |
| `scripts/check_structure.ps1` | PASS |
| `git diff --check` | PASS; có thông báo LF/CRLF của Git |

Maven executable dùng thực tế: `C:/Users/ADMIN/.m2/wrapper/dists/apache-maven-3.9.9-bin/4nf9hui3q3djbarqar9g711ggc/apache-maven-3.9.9/bin/mvn.cmd`. Các lệnh chạy từ `backend`, dùng `-o` để tránh tải dependency:

```powershell
# MariaDB: database riêng đã tạo trước, không dùng cirvia để chạy tests.
& $mvn -o -q -l target/fix-v6-mariadb.log test `
  '-Dspring.datasource.url=jdbc:mysql://127.0.0.1:3306/cirvia_fix_v6_tests_20261111' `
  '-Dspring.datasource.username=root' `
  '-Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver' `
  '-Dspring.jpa.hibernate.ddl-auto=validate' `
  '-Dspring.jpa.properties.hibernate.dialect=org.hibernate.dialect.MySQLDialect' `
  '-Dspring.flyway.enabled=true' '-Dspring.test.mockmvc.print=NONE'

# MySQL: cùng các override, đổi URL sang DB riêng trên 3308 và chạy package.
& $mvn -o -q -l target/fix-v6-mysql.log package `
  '-Dspring.datasource.url=jdbc:mysql://127.0.0.1:3308/cirvia_fix_v6_mysql_20261111' `
  '-Dspring.datasource.username=root' `
  '-Dspring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver' `
  '-Dspring.jpa.hibernate.ddl-auto=validate' `
  '-Dspring.jpa.properties.hibernate.dialect=org.hibernate.dialect.MySQLDialect' `
  '-Dspring.flyway.enabled=true' '-Dspring.test.mockmvc.print=NONE'

& $mvn -o -q -l target/fix-v6-h2.log test '-Dspring.test.mockmvc.print=NONE'
```

Evidence ignored dưới `backend/target`: `fix-v6-mariadb-reports/`, `fix-v6-mysql-reports/`, các Maven log ở trên; `fix-v6-restore.log`, `fix-v6-actual-recovery.log`, `fix-v6-existing-mysql.log`, `fix-v6-startup.log`, `fix-v6-data-before.sql`, `fix-v6-data-after.sql`, `fix-v6-data-final.sql`. Bản backup và database kiểm thử được giữ lại, không đưa vào Git.

## Lỗi đã xử lý và giới hạn

- Test mới ban đầu so chuỗi đường dẫn filesystem `/` với dạng `\` Flyway chuẩn hóa trên Windows. Đã sửa assertion so locations trước/sau, không đổi code ứng dụng hoặc bỏ kiểm tra; full suites cuối đều qua.
- Lệnh phụ `dependency:build-classpath` không chạy được vì Maven thử ghi metadata vào thư mục plugin cache không được phép. Dùng classpath đã có trong Surefire XML để chạy các công cụ xác minh, không đổi dependency hoặc xin quyền thêm.
- Flyway 10.10.0 vẫn có cảnh báo hỗ trợ MySQL mới đến 8.1 khi chạy 8.4; kiểm chứng trên 8.4 ở trên thành công, không nâng phiên bản trong task này.
- Không chạy lại Flutter/Web vì không sửa hai ứng dụng đó. Không tắt/tạo lại dịch vụ MariaDB của người dùng. Đã dừng backend xác minh trên 18080 và MySQL kiểm thử trên 3308 sau khi xong.
- Cấu hình IntelliJ hiện có có thể chạy lại bình thường. Nếu người vận hành tự thay hoàn toàn `spring.flyway.locations`, cần tự chỉ định đúng vendor location. Một failed migration khác hoặc schema khác cần kiểm tra riêng, không dùng quy trình repair này một cách mù quáng.
- Các test cũ dùng một số email fixture cố định: để chạy lại full suite với database thật, dùng database kiểm thử mới. Không reset database người dùng.

Tham chiếu cú pháp [MariaDB ALTER TABLE](https://mariadb.com/docs/server/reference/sql-statements/data-definition/alter/alter-table) và [Flyway locations](https://documentation.red-gate.com/flyway/reference/configuration/flyway-namespace/flyway-locations-setting). Không có phần sửa lỗi được giao còn dang dở; chưa commit/push.
