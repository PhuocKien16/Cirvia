# 0022 — D6: composer dùng chung cho Create/Edit

Ngày: 16/11/2026. Phạm vi D6 UI, không D6A/D6B.

CreatePostScreen và EditPostScreen là các wrapper giữ nguyên constructor/route/result. PostComposer dùng theme cộng đồng, dữ liệu AuthController/PostModel và PostController hiện có. Nội dung/location/local image/discard/loading/error là state presentation dùng chung; không có HTTP trong widget. PostMediaPreview hiển thị đúng một local File hoặc URL có sẵn, sẵn để tái sử dụng nhưng không giả lập nhiều ảnh.

Contract đã kiểm: CreatePostRequest/UpdatePostRequest yêu cầu text không trống, tối đa 3000 UTF-16 code units; imageUrl đơn; removeImage là cờ xóa ảnh. MediaStorageService nhận JPEG/PNG/WebP tối đa 5 MiB và 20 MP. Counter/validation theo dữ liệu gửi thật sau trim; giữ tùy chọn location có sẵn. Không thay API, controller/repository/model, schema, Flyway, auth hoặc manifest/dependency.

Submit chỉ pop khi controller xác nhận success (Create trả true, Edit trả PostModel). PopScope bảo vệ draft trên Back/system gesture, chặn đóng lúc đang submit, không hỏi lại khi success. Quyền edit vẫn chỉ tác giả và backend quyết định; phiên thay đổi không được thấy draft cũ. ImagePicker vẫn chọn một ảnh qua gallery/camera, kích thước/chất lượng như trước. Không quảng bá video, 5 ảnh, audience selector hoặc AI button không có chức năng.

Không thêm lưu draft xuống đĩa hoặc khôi phục sau process death; các state hiện có giữ khi resize/keyboard/rotation trong cùng Flutter Activity. D6A cần yêu cầu và phê duyệt riêng trước khi thay model/media/schema. Báo cáo thực chạy: `project/docs/reports/d6-create-edit-post-redesign.md`.
