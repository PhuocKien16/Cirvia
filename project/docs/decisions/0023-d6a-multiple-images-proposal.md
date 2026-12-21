# 0023 — D6A: phương án nhiều ảnh đã duyệt

Ngày 16/11/2026. Chỉ D6A, không video/D6B. **Người dùng đã duyệt: “Duyệt V12 và phương án D6A”.** V12 đã kiểm trên MySQL QA; lúc preflight DB dev chính đã ở V12 và backend IntelliJ đã nạp các service media D6A. Backup dev được tạo tại trạng thái V12, không được coi là backup trước migration. Kiểm chứng E2E đang hoàn tất.

## Hiện trạng trước D6A đã kiểm chứng

- `Post.imageUrl` → `posts.image_url VARCHAR(500)` trong V3; Flyway hiện có đến V11. Không có bảng media nhiều ảnh.
- `CreatePostRequest`/`UpdatePostRequest` nhận một `imageUrl`; update có `removeImage`. `PostResponseDto` và `PublicPostResponseDto`, Flutter PostDto/PostModel/mapper/repository/controller chỉ biết một ảnh.
- Endpoint thật: `POST /api/v1/media/upload` multipart field `file` → 201 `{url}`; `POST /api/v1/posts`; `PATCH /api/v1/posts/{id}`; đọc qua Feed, Detail, `/posts/me`, `/users/{id}/posts`, `/posts/saved`.
- MediaStorageService đang dùng thư mục local `uploads`, không có Cloudinary đang hoạt động trong luồng này. Tên file `{ownerId}-{UUID}.{extension}`; kiểm tra nội dung bằng ImageIO, JPEG/PNG/WebP, 5 MiB và 20 MP. `/uploads/**` hiện đọc công khai; D6A không đổi cơ chế truy cập đó.
- Avatar có kiểm tra owner + file; post hiện chưa xác minh ownership URL và chưa có cleanup upload. Thêm nhiều ảnh cần kiểm tra reference phía server và cleanup an toàn, không chỉ kiểm tra extension ở Flutter.
- Tất cả Home/My Profile/Public Profile/Saved/Detail dùng PostCardWidget. D5 title động và inline comments đã có; D6 đã có PostComposer dùng chung. Giữ các component này.

## SQL cụ thể để duyệt

[V12 bản đề xuất](../../../backend/src/main/resources/db/proposed/V12__post_multiple_images.sql), nằm ngoài Flyway active location.

1. `media_uploads`: metadata cho **upload mới sau khi triển khai D6A**; owner FK, storage key/URL unique, thời gian. Cần bảng này để cleanup chỉ nhận diện đúng upload mới, không đụng ảnh cũ hoặc avatar đang dùng; không lưu binary/BLOB.
2. `post_media`: id thật, post FK, upload FK tùy chọn cho legacy, type IMAGE, URL, sort order và timestamp; unique(post, order), index(upload). Service giới hạn 5 và dùng transaction/lock khi thay danh sách.

**Không sửa/xóa migration cũ; không bỏ cột image_url; không reseed, truncate hoặc backfill hàng loạt.** Legacy đọc fallback từ image_url. Ghi mới đồng bộ image_url với ảnh đầu, để client cũ vẫn thấy ảnh bìa. Khi user sửa một bài legacy, chỉ materialize metadata của đúng ảnh cũ được giữ trong thao tác đó.

Trình tự sau duyệt: triển khai code/tests → backup metadata dev và kiểm tra Flyway history/version → thử V12 trên MySQL test riêng → E2E/compatibility → mới áp dụng dev chính. Không áp dụng lên production. Nếu V12/version thực tế xung đột sẽ dừng và cập nhật phương án trước khi chạy.

Rollback không phá dữ liệu: trả app/backend cũ, giữ hai bảng và Flyway history, dùng image_url ảnh đầu; không DROP bảng và không xóa ảnh. Các ảnh thứ 2–5 vẫn giữ trong post_media để phục hồi bản mới. Nếu cần khôi phục backup sau khi có ghi mới phải lập phương án riêng và duyệt; không coi DDL MySQL là transaction rollback.

## API diff đề xuất (chưa phải API đang hoạt động)

Giữ nguyên các route và field cũ. Không đổi JWT/quyền tác giả, block/visibility, Like/Comment/Save/Share hoặc thread.

| API | Thay đổi cộng thêm |
| --- | --- |
| POST/PATCH posts | Optional `imageUrls: string[]`, thứ tự mảng là thứ tự ảnh. Max 5, không trùng URL. New array và `imageUrl`/`removeImage:true` cùng xuất hiện: 400 vì mâu thuẫn. |
| GET/POST/PATCH post response và PublicPostResponseDto | Thêm `media: [{id, type: "IMAGE", url, sortOrder}]`; giữ `imageUrl` ảnh đầu hoặc null. Legacy fallback có id null vì chưa có row; không tự tạo ID giả. |
| POST media/upload | Giữ multipart `file`, response 201 `{url}`; ghi metadata upload mới. Không đổi giới hạn/decoder/provider. |
| DELETE `/api/v1/media/uploads/{storageKey}` (mới) | Cleanup upload mới thuộc chính người đăng nhập, chỉ khi không được tham chiếu bởi post_media, posts.image_url hoặc users.avatar_id; lock metadata và kiểm lại reference trong transaction. Không xóa file legacy không có media_uploads row. |

Ví dụ payload **đề xuất**, không dùng làm dữ liệu production/mock:

```json
{"text":"<nội dung người dùng>","imageUrls":["<URL upload thật thứ nhất>","<URL upload thật thứ hai>"],"locationName":null}
```

PATCH mới: thiếu imageUrls → giữ media; `[]` → bỏ mọi ảnh sau save thành công; danh sách không rỗng → giữ/thêm/bỏ/sắp xếp theo mảng. Service chỉ nhận upload thuộc người sửa, hoặc URL đang có trên chính bài mà người đó có quyền sửa. Không được lấy media của tài khoản khác.

Client legacy: chỉ đổi text → giữ toàn bộ ảnh; imageUrl mới → thay ảnh đầu và giữ các ảnh sau; removeImage=true → bỏ ảnh đầu đang nhìn thấy, giữ các ảnh sau. Với bài 0/1 ảnh hành vi không đổi. Client mới luôn dùng imageUrls rõ ràng khi chỉnh ảnh. Các request ambiguous bị từ chối, không âm thầm mất ảnh.

Cleanup: upload tuần tự/có tiến độ, giữ local draft; nếu upload/save lỗi thì xin cleanup đúng các upload mới chưa dùng, không đụng ảnh đã gắn/ảnh legacy. Sau timeout không xóa file nếu server đã commit reference. Xóa/thay ảnh của bài chỉ unlink sau transaction thành công; không chạy job quét/xóa hàng loạt. D6A không bổ sung cam kết exactly-once cho lỗi mạng; giữ guard chống double tap và xử lý kết quả không chắc chắn rõ ràng.

Fallback cho upload mất phản hồi/hết phiên: lần upload tiếp theo của cùng chủ sở hữu xem tối đa 5 metadata chưa dùng đã quá 24 giờ, rồi dọn từng file qua transaction mới với lock/reference check. Không quét thư mục, không chạy job toàn hệ thống, không xóa ảnh legacy hoặc ảnh đang được tham chiếu. Cleanup này có thể chờ đến lần upload tiếp theo; các lỗi cleanup được ghi nhận và draft vẫn được giữ.

## File dự kiến sau duyệt

- Backend: posts dto/service/repository, PostResponseDto/PublicPostResponseDto; thêm PostMedia entity/repository/service; media controller/storage + Upload entity/repository/service; test ownership/count/order/cleanup; V12 active chỉ sau duyệt.
- Contract: cập nhật `project/contracts/openapi.yaml` sau khi implement DTO thật.
- Flutter: posts DTO/model/mapper/repository/controller; profile public mapper nếu cần; PostComposer thumbnail picker; PostMediaCarousel/fullscreen dùng chung qua PostCardWidget; tests. Không nâng dependency nếu ImagePicker/PageView/InteractiveViewer hiện có đáp ứng.
- Không thay auth/router/CI/guard, không đổi các màn không liên quan, không rewrite D5 comments.

## Gate và kiểm tra

Nguồn: [D6A §1 và §6](../../prompts/mobile/design/D6A-Cirvia-Multiple-Images-Instagram-Carousel-Codex-FULL.md): “request explicit approval BEFORE applying schema/data changes”. FAST §2.B.7 cũng yêu cầu duyệt migration riêng. Lệnh tiếp tục D6A cho phép audit/preparation, chưa thay thế bước duyệt SQL cụ thể này.

Trước khi duyệt chỉ chuẩn bị SQL/tài liệu và carousel UI cho dữ liệu một ảnh hiện có. Không quảng bá 5 ảnh hoặc bật picker nhiều ảnh khi backend chưa hỗ trợ. Toàn bộ feature, migration, API multi-image và E2E nhiều ảnh chưa được nghiệm thu cho đến khi được duyệt và triển khai/test thật.
