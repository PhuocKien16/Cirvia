# Phạm vi thay đổi
| Loại nhiệm vụ | Được sửa | Phải giữ |
|---|---|---|
| Web UI | features/*/presentation, shared/components, shared/styles, app/layouts | domain/data, core, router, auth store, contracts, backend, manifest |
| Mobile UI | features/*/presentation/screens và widgets, shared/widgets, shared/theme | controllers, domain/data, app/router, core, Android config, pubspec |
| Kết nối API | repository, DTO mapping, controller/composable theo task | Không tự thay hợp đồng server |
| Backend nghiệp vụ | module được giao, migration mới, test | Không sửa migration đã áp dụng |
| Bootstrap | manifest, runner, router, dependency injection, CI | Giữ kiến trúc và ghi phiên bản thật |

Mọi thay đổi cấu trúc: ghi lý do, file bị ảnh hưởng, ảnh hưởng API/database và cách kiểm thử trong docs/decisions. Không đòi hỏi xác nhận lại nếu người dùng đã giao rõ thay đổi đó.
Guard dùng danh sách trong scripts/ui-allowlist.json. Nó chỉ so hash toàn cây và thêm/xóa file ngoài vùng cho phép; không hiểu nội dung code. Người kiểm tra vẫn phải đọc diff và chạy test. CI guard cần baseline từ nhánh gốc đáng tin cậy nếu muốn chống sửa chính guard; gói này chưa triển khai cơ chế chống can thiệp đó.
