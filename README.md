# Cirvia — Nền tảng Cộng đồng Sinh viên & Kiểm duyệt AI

## Hiện trạng Dự án (Baseline 1.0)
Bộ khung kiến trúc module đã được chuẩn bị đầy đủ cho cả 3 ứng dụng:
- **Backend**: Spring Boot 3.3.5 REST API, Spring Security, Spring Data JPA, Flyway, MySQL driver, JWT Token Provider, API Health, và Luồng Xác thực/Phân quyền USER/ADMIN.
- **Web Admin**: Vue 3 + Vite + PrimeVue 4 + TypeScript + Pinia, Clean Architecture (Domain - Data - Application - Presentation), router guards kiểm tra quyền ADMIN, hỗ trợ song song chế độ API và Mock.
- **Mobile App**: Flutter Android (`cirvia_mobile`), Clean Architecture (Features/Domain/Data/Presentation), Controller + Repository Pattern, hỗ trợ song song chế độ API và Mock qua `--dart-define`.
- **Hợp đồng & Kiểm duyệt**: Không có logic Chat/Voice Call (chuyển sang giai đoạn B theo đúng lộ trình).

## Hướng dẫn Khởi chạy
Xem chi tiết hướng dẫn thiết lập môi trường và chạy từng ứng dụng tại:
👉 **[project/docs/RUN_GUIDE_WINDOWS.md](project/docs/RUN_GUIDE_WINDOWS.md)**

Kiểm tra cấu trúc dự án:
```powershell
powershell -ExecutionPolicy Bypass -File scripts\check_structure.ps1
```

## Công nghệ đã chốt
Flutter + Dart Android; Vue 3 + Vite + PrimeVue 4; Vue Router; Pinia xác thực; Axios; Spring Boot REST + Spring Security; MySQL; Cloudinary; OpenAPI/Swagger UI. Antigravity hỗ trợ code, Git/GitHub lưu phiên bản.

## Giới hạn
Quy tắc là hướng dẫn cho AI, không phải sandbox. Bộ kiểm tra phát hiện thay đổi ngoài vùng UI bằng hash; không chứng minh code đúng, không kiểm tra an ninh đầy đủ và không thay thế build/test. Không tự tạo khóa bí mật, không mock quyền admin để chạy thật.
