# Bootstrap một lần trên máy phát triển
## 0 Trước khi sinh dự án
Cài JDK, Maven, Node/npm, Flutter SDK/Android toolchain, Python 3 và Git. Kiểm tra phiên bản ổn định tương thích từ tài liệu chính thức tại thời điểm cài; không lấy latest tùy tiện. Ghi kết quả vào docs/TOOLCHAIN.md.
Chọn package Java `vn.cirvia`, app Flutter `cirvia_mobile`. Chưa cần Docker/Redis/Kafka.
`git init`, `git add .`, `git commit -m "chore: architecture scaffold"`.

## 1 Web admin
Sinh Vue TypeScript bằng create-vue vào thư mục TẠM ngoài cây này. Chọn Router, Pinia, Vitest, ESLint, Prettier. Không sinh đè web-admin.
Cài PrimeVue 4 và Axios theo tài liệu chính thức. Copy các file framework/package/tsconfig/vite/index từ bản sinh sang web-admin, giữ AGENTS và feature boundaries. Di chuyển bootstrap vào src/app; entry src/main.ts chỉ mount app. Router nằm src/app/router; theme chung shared/styles.
Hoàn thiện repository interface + mock/API implementations trước khi nối màn hình. Vue không import Dart/Java. Commit package-lock.json sau install thành công.
Chạy lint, typecheck, unit tests và production build theo scripts thực tế trong package.json; ghi chính xác lệnh vào README web.

## 2 Backend
Sinh từ Spring Initializr vào thư mục tạm: Maven, Java, group vn.cirvia, artifact cirvia-backend. Chọn bộ Java/Spring Boot tương thích; Spring Web, Validation, Security, Data JPA, MySQL Driver, Flyway; tích hợp springdoc phiên bản tương thích sau khi kiểm tra tài liệu.
Copy pom.xml, mvnw, mvnw.cmd, .mvn, application class và cấu hình vào backend. Không ghi đè README/AGENTS/module boundaries. Main class đặt tại vn.cirvia.
Tạo /api/v1/health đúng contracts/openapi.yaml. Cho phép anonymous CHỈ health khi bootstrap; API còn lại deny by default cho tới khi có xác thực. Tạo test health và test API được bảo vệ.
Chốt auth web/mobile: cách cấp/thu hồi phiên, timeout, CSRF nếu dùng cookie và CORS origin cụ thể. Không tắt Security toàn cục để UI chạy.
MySQL thật là mục tiêu; kiểm tra engine nếu đang dùng gói XAMPP. Không tự đổi sang H2 để báo tích hợp đã pass.
Thêm Flyway V1 khi ERD đã chốt; dùng schema validate, không dùng ddl-auto=update làm nguồn schema. Commit Maven wrapper thật.

## 3 Mobile
Chạy `flutter create --platforms=android --org vn.cirvia --project-name cirvia_mobile <thu-muc-tam>` ngoài cây dự án.
Copy Android runner, pubspec, analysis_options, metadata và entry cần thiết vào mobile; giữ các thư mục kiến trúc. Chọn và ghi ADR về state management/router/HTTP trước khi thêm dependencies; chưa khóa một thư viện Dart không được người dùng lựa chọn.
Tạo main.dart mỏng, app bootstrap, router, theme, repository injection và màn hình health. API base URL lấy từ --dart-define. Máy ảo/điện thoại có địa chỉ backend khác nhau; không hardcode localhost cho mọi môi trường.
Chạy flutter pub get, flutter analyze, flutter test, flutter build apk --debug. Commit pubspec.lock của ứng dụng.

## 4 Khóa baseline chạy được
Điền docs/TOOLCHAIN.md, thêm .env local từ example, không commit secret. MySQL/Cloudinary/AI key chỉ backend. Kết nối health từ hai client; kiểm tra MySQL riêng, health không được giả là DB probe.
Chạy scripts/check_structure.py; thêm CI build từng app khi manifest/runner đã có. CI hiện có chỉ kiểm tra cấu trúc. Commit baseline. Bây giờ mới dùng prompt UI.
