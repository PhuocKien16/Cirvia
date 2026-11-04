# Prompt giao task giao diện web admin
Đọc AGENTS.md ở root và ứng dụng, docs/ARCHITECTURE.md, docs/UI-HANDOFF.md, docs/CHANGE-POLICY.md.
Nhiệm vụ: thiết kế màn hình [TÊN MÀN HÌNH] theo [ẢNH/LINK]. Mã chức năng: [MÃ].
Chỉ sửa vùng UI được scripts/ui-allowlist.json cho phép. Không sửa auth, router, controller/composable nghiệp vụ, DTO, repository, backend, contracts, dependency, lockfile hoặc rules.
Đọc interface/viewmodel có sẵn trước. Nếu chưa có, liệt kê chính xác phần cần bootstrap/integration; không tự giả API hoặc đăng nhập. Nếu task đã bao gồm integration rõ ràng, báo phần mở rộng phạm vi và kiểm thử tương ứng.
Làm đủ loading, empty, error và dữ liệu thật/mẫu được inject sẵn. Không tự fallback mock. Không import network trong UI.
Trước khi sửa liệt kê file dự định đổi, không cần dừng xin phép với thay đổi UI đã giao. Sau khi sửa chạy ui_guard.py check và build/test đã có; báo rõ lệnh chưa chạy được. Không sửa guard hay tái tạo snapshot.
