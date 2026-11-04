# ADR 0001 Cấu trúc dự án
Trạng thái: baseline đề xuất để triển khai.
Chọn monorepo backend/web-admin/mobile. Web dùng TypeScript (đề xuất bổ sung để kiểm tra kiểu), Vue 3/PrimeVue 4. Tổ chức feature-first, UI tách data/domain. Không dùng microservice, không xây generic base service cho mọi bảng.
Chưa quyết định: thư viện state/router Flutter; cơ chế token/session; nhà cung cấp AI; triển khai production; ERD và API nghiệp vụ. Quyết định từng mục trước task phụ thuộc, không để AI tự chọn khi thiết kế màn hình.
