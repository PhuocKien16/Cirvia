# Phiên bản công cụ & Môi trường phát triển trên Windows

Đã rà soát thực tế trên máy chủ phát triển (Windows 11):

| Công cụ | Phiên bản / Vị trí | Lệnh kiểm tra | Trạng thái hiện tại |
|---|---|---|---|
| Java (JDK) | OpenJDK 25.0.3 (Android Studio JBR: `C:\Program Files\Android\Android Studio\jbr\bin\java.exe`) | `java -version` | Đã có sẵn |
| Maven wrapper | Maven Wrapper 3.9.9 / 3.3.2 tại `backend/mvnw.cmd` | `mvnw.cmd -v` | Đã cấu hình bộ khung |
| Node.js / npm | Node.js v20+ / npm v10+ (cần cài đặt qua winget hoặc nodejs.org) | `node -v` / `npm -v` | Chờ cài đặt trên máy |
| Flutter SDK | Flutter 3.24+ / Dart 3.5+ (cài vào `C:\src\flutter` hoặc qua Git) | `flutter --version` | Chờ cài đặt trên máy |
| MySQL Server | MySQL 8.0+ (hoặc XAMPP / MariaDB trên cổng 3306) | `mysql --version` / `SELECT VERSION();` | Chờ khởi động |

## Ghi chú tương thích
- Backend: Sử dụng Spring Boot 3.3.5 với target Java 17 bytecode, tương thích hoàn toàn với OpenJDK 17, 21 và 25.
- Web Admin: Vue 3.5+, Vite 6, PrimeVue 4, Pinia, TypeScript.
- Mobile: Flutter Android SDK 35, minSdk 24, compile target Java 17.
