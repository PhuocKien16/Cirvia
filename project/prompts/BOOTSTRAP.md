# Prompt bootstrap
Đọc START-HERE.md, docs/BOOTSTRAP.md và toàn bộ AGENTS.md liên quan. Nhiệm vụ này cho phép thêm manifest/runner/entry/router/injection/test/CI cần thiết để biến bộ khung thành ba dự án tối thiểu build được. Giữ cây feature-first.
Kiểm tra toolchain, chọn phiên bản tương thích từ nguồn chính thức và ghi TOOLCHAIN. Sinh framework ở thư mục tạm, không ghi đè toàn cây. Không triển khai hàng loạt chức năng nghiệp vụ.
Hoàn thiện backend health, hai client gọi health, xác nhận kết nối MySQL riêng; bảo vệ API còn lại. Không giả auth hay báo test đã pass. Chốt quyết định xác thực và Flutter state/router trước task phụ thuộc. Sinh lockfile/wrapper thật và cập nhật lệnh build trong README từng app. Báo những gì đã chạy được và blocker.
