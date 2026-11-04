# Thứ tự sử dụng
1. Mở toàn bộ thư mục `Cirvia` trong môi trường phát triển (Antigravity IDE / VS Code / IntelliJ IDEA).
2. Đọc `project/docs/BOOTSTRAP.md` và `project/docs/RUN_GUIDE_WINDOWS.md`.
3. Bộ khung và luồng xác thực / phân quyền (Auth & Health) đã được chuẩn bị theo kiến trúc module:
   - Backend: Spring Boot 3, Spring Security, JWT, session revocation qua `user_sessions`, Flyway migrations V1 & V2.
   - Web Admin: Vue 3 + PrimeVue 4, Clean Architecture, kiểm tra quyền ADMIN, hỗ trợ song song API và Mock.
   - Mobile: Flutter Android, Clean Architecture, phục hồi phiên, mã hóa phiên, hỗ trợ song song API và Mock.
4. Chạy kiểm tra cấu trúc:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\check_structure.ps1
   ```
5. Bắt đầu task UI: tuân thủ phân quyền và kiến trúc module; chỉ sửa presentation và component được phép trong `scripts/ui-allowlist.json`.
6. `python scripts/ui_guard.py snapshot --target web` (hoặc `--target mobile`).
7. Dùng `project/prompts/WEB-UI.md` hoặc `project/prompts/MOBILE-UI.md`.
8. `python scripts/ui_guard.py check`; chạy build/test liên quan và xem `git diff`.
9. Không dùng `git reset --hard` để vượt kiểm tra.
