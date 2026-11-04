# Cấu hình
API_BASE_URL và DATA_MODE truyền qua --dart-define sau bootstrap. Không có secret trong Dart.
DATA_MODE=mock chỉ được wiring rõ ràng trong app composition root. Mạng lỗi không tự chuyển thành mock.
