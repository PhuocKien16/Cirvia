# 06 Backlog và nghiệm thu
## Cách sử dụng
Tất cả task bắt đầu Chưa làm. Dùng trạng thái Chưa làm / Đang làm / Chờ kiểm thử / Hoàn thành / Bị chặn. Mỗi task cần một commit hoặc nhóm thay đổi có thể review; không làm cả module bằng một prompt lớn. Tuần là kế hoạch tương đối, chưa gắn ngày bắt đầu/hạn nộp. Giả định 18–24 giờ mỗi tuần; cuối tuần cập nhật theo thời gian thực tế.

## Công việc tuần đầu
| Task | Việc làm | Đầu ra | Phụ thuộc | Ước lượng | Trạng thái |
|---|---|---|---|---|---|
| PLAN-01 | Đọc và rà phạm vi 01, đánh dấu yêu cầu cần sửa | Baseline chức năng có mã | Không | 2 giờ | Chờ rà soát |
| PLAN-02 | Rà quyền/trạng thái và các ngoại lệ trong 02 | Ma trận quyền thống nhất | PLAN-01 | 3 giờ | Chờ rà soát |
| PLAN-03 | Đi qua F01–F10 với ví dụ cụ thể | Ghi mâu thuẫn và sửa đồng bộ | PLAN-02 | 3 giờ | Chờ rà soát |
| PLAN-04 | Vẽ wireframe từ đặc tả 04 | Các màn hình lõi có loading/empty/error; chat/call chỉ giữ sơ đồ dự kiến | PLAN-03 | 4 giờ | Chưa làm |
| PLAN-05 | Rà mô hình dữ liệu và API sơ bộ | D01–D08 theo lõi; D09–D11 đặt backlog B | PLAN-03 | 3 giờ | Chờ rà soát |
| PLAN-06 | Chọn backlog tuần 2, kiểm tra traceability | Task và tiêu chí rõ, tránh task lớn | PLAN-04, PLAN-05 | 2 giờ | Chưa làm |
| PLAN-07 | Chuẩn bị môi trường và Git baseline theo bộ khung | Ghi toolchain, giữ cấu trúc, chưa code nghiệp vụ | PLAN-05 | 3 giờ | Chưa làm |

Tài liệu đã được soạn không có nghĩa nhiệm vụ rà soát, wireframe hoặc bootstrap đã hoàn thành.

## Giai đoạn A theo lộ trình lõi 9 tuần
Đây là lịch ưu tiên hiện hành. Không nén chat/call vào tuần 7–8, không bỏ Web Admin hoặc AI để nhường chỗ cho chat. Tuần tính tương đối; chưa suy ra tiến độ đã hoàn thành từ ngày hiện tại.
| Tuần | Trọng tâm | Điều kiện kết thúc |
|---|---|---|
| 1 | Yêu cầu, quyền, luồng, màn hình, nền cấu trúc | Phạm vi thống nhất và backlog tuần 2 |
| 2 | Wireframe, ERD, OpenAPI, D01–D08 theo hạn; spike AI; rà ranh giới mở rộng, không spike chat | Hợp đồng đủ cho auth/bài viết, chọn AI khả thi |
| 3 | Bootstrap, auth, profile API, API bài/bình luận/thích | Test API bằng hai USER và ADMIN; client gọi health |
| 4 | Flutter cốt lõi, upload ảnh, nối API | Đăng bài, bình luận, thích, hồ sơ từ thiết bị |
| 5 | Web admin, báo cáo, hàng đợi thủ công, audit | App báo cáo → admin xử lý → kết quả lưu |
| 6 | AI job, rules spam, kết quả và lỗi | Phân tích thật, không áp nhầm revision |
| 7 | Quyết định đầy đủ, hạn chế, notices, khiếu nại | Luồng F05–F08 xuyên suốt và quyền đúng |
| 8 | Kiểm thử tích hợp, đánh giá AI, sửa lỗi | Kết quả thực tế, không lỗi chặn luồng |
| 9 | Cài lại, APK, dữ liệu demo, báo cáo/slide | Demo lặp lại được, backup/restore và tài liệu |

## Phụ thuộc triển khai
Auth → profile/posts → comments/likes → reports/cases → decisions/notices → appeals. Hàng đợi thủ công phải tồn tại trước khi thêm nguồn AI. Job interface có từ tạo bài; provider tích hợp tuần 6 sau spike tuần 2. USER hạn chế cần được kiểm tra trong mọi service ghi nội dung, không thêm riêng ở UI cuối kỳ.
Bootstrap web/mobile/backend có thể làm từng phần tuần 2–3; không bỏ ERD/auth design chỉ để có màn hình nhanh. Mock không được coi là tích hợp thật.

## Checklist dùng cho mỗi chức năng
1. Đọc feature ID, quyền, luồng và màn hình; chốt schema phụ thuộc.
2. Data/backend: migration cần thiết, validation, ownership, transaction/version, response/error.
3. Integration/UI: adapter mapping → controller/composable → màn hình; loading/empty/error; đúng theme.
4. Kiểm thử: happy path, dữ liệu sai, quyền sai, thay đổi đồng thời khi liên quan.
5. Chạy build/test liên quan, kiểm tra diff và lưu minh chứng; cập nhật trạng thái thật.
Không phải chức năng nào cũng cần một bảng, một endpoint hoặc một màn hình riêng; tái sử dụng chức năng đã có, không viết trùng.

## Backlog theo chức năng
Hàng dưới ánh xạ việc thực hiện vào tiêu chí ở 01. Hạng mục backend cốt lõi có thể bắt đầu tuần 3 dù tuần hoàn thiện client là 4. Mọi chức năng đang Chưa làm.
| Mã | Backend hoặc nền tảng | Client hoặc đánh giá | Nghiệm thu tham chiếu | Tuần hoàn thiện |
|---|---|---|---|---|
| AUTH-01 | Validation/quyền và dữ liệu cho đăng ký; theo F01 | Tích hợp M01; đủ trạng thái UI | Email chuẩn hóa duy nhất; không nhận role từ client; trả lỗi trường hợp lệ. | 3 |
| AUTH-02 | Validation/quyền và dữ liệu cho đăng nhập; theo F01 | Tích hợp M02, A01; đủ trạng thái UI | Sai mật khẩu không tạo phiên; tài khoản USER không vào admin. | 3 |
| AUTH-03 | Validation/quyền và dữ liệu cho duy trì phiên; theo F01 | Tích hợp M02, A01; đủ trạng thái UI | Không tin role do client lưu; phiên hết hạn đưa về đăng nhập. | 3 |
| AUTH-04 | Validation/quyền và dữ liệu cho đăng xuất; theo F01 | Tích hợp M09, A01; đủ trạng thái UI | Dùng lại credential của phiên đã thu hồi không truy cập được API bảo vệ. | 3 |
| AUTH-05 | Validation/quyền và dữ liệu cho phiên hết hạn; theo F01 | Tích hợp M02, A01; đủ trạng thái UI | Không lặp yêu cầu vô hạn; có thông báo và đường đăng nhập lại. | 3 |
| AUTH-06 | Validation/quyền và dữ liệu cho trạng thái hạn chế; theo F08 | Tích hợp M09, M12; đủ trạng thái UI | Vẫn đọc và khiếu nại; hành động bị cấm bị backend từ chối. | 7 |
| PROFILE-01 | Validation/quyền và dữ liệu cho hồ sơ của tôi; theo F09 | Tích hợp M09; đủ trạng thái UI | Hiển thị bài bị ẩn cho chính tác giả; không lộ cho người khác. | 4 |
| PROFILE-02 | Validation/quyền và dữ liệu cho sửa hồ sơ; theo F09 | Tích hợp M10; đủ trạng thái UI | Chỉ sửa hồ sơ mình; email và role không thay đổi. | 4 |
| PROFILE-03 | Validation/quyền và dữ liệu cho ảnh đại diện; theo F09 | Tích hợp M10; đủ trạng thái UI | Kiểm tra loại/kích thước; lỗi upload không làm mất avatar hiện tại. | 4 |
| PROFILE-04 | Validation/quyền và dữ liệu cho bài viết của tôi; theo F09 | Tích hợp M09; đủ trạng thái UI | Phân biệt công khai/bị ẩn, không trộn bài người khác. | 4 |
| PROFILE-05 | Validation/quyền và dữ liệu cho hồ sơ công khai; theo F09 | Tích hợp M08; đủ trạng thái UI | Không trả email, trạng thái xử phạt riêng tư hoặc nội dung bị ẩn. | 4 |
| FEED-01 | Validation/quyền và dữ liệu cho bảng tin; theo F02 | Tích hợp M03; đủ trạng thái UI | Phân trang có thứ tự ổn định theo createdAt và id; có loading/empty/error. | 4 |
| POST-01 | Validation/quyền và dữ liệu cho tạo bài; theo F02 | Tích hợp M05; đủ trạng thái UI | Lưu nội dung và tác vụ nguyên tử trong DB; có thể đọc bài sau khi tạo. | 4 |
| POST-02 | Validation/quyền và dữ liệu cho sửa bài; theo F03 | Tích hợp M06; đủ trạng thái UI | Tăng revision; thay văn bản tạo phân tích mới; bài bị ẩn vẫn ẩn. | 4 |
| POST-03 | Validation/quyền và dữ liệu cho xóa bài; theo F03 | Tích hợp M04, M09; đủ trạng thái UI | Không còn truy cập công khai; giữ bằng chứng kiểm duyệt có quyền truy cập riêng. | 4 |
| POST-04 | Validation/quyền và dữ liệu cho chi tiết bài; theo F02 | Tích hợp M04; đủ trạng thái UI | Bài không được phép xem không trả nội dung hoặc ảnh cho người không có quyền. | 4 |
| COMMENT-01 | Validation/quyền và dữ liệu cho đọc và viết bình luận; theo F04 | Tích hợp M04; đủ trạng thái UI | Không bình luận bài ẩn/xóa; tạo tác vụ AI cho bình luận mới. | 4 |
| COMMENT-02 | Validation/quyền và dữ liệu cho sửa và xóa bình luận; theo F04 | Tích hợp M04; đủ trạng thái UI | Sửa tăng revision; xóa mềm; nội dung ẩn không tự được khôi phục. | 4 |
| LIKE-01 | Validation/quyền và dữ liệu cho thích và bỏ thích; theo F04 | Tích hợp M03, M04; đủ trạng thái UI | Unique user/post; thích/bỏ thích lặp không tăng sai bộ đếm. | 4 |
| REPORT-01 | Validation/quyền và dữ liệu cho gửi báo cáo; theo F05 | Tích hợp M07; đủ trạng thái UI | Không báo cáo mình; không có hai báo cáo đang mở của một người cho cùng nội dung. | 5 |
| REPORT-02 | Validation/quyền và dữ liệu cho theo dõi báo cáo; theo F05 | Tích hợp M11; đủ trạng thái UI | Chỉ chủ báo cáo xem; trả trạng thái và kết luận không lộ nội bộ nhạy cảm. | 5 |
| NOTICE-01 | Validation/quyền và dữ liệu cho xem quyết định; theo F07 | Tích hợp M12; đủ trạng thái UI | Chỉ người nhận xem; tải lại lấy trạng thái mới; chưa có push. | 7 |
| APPEAL-01 | Validation/quyền và dữ liệu cho gửi khiếu nại; theo F07 | Tích hợp M13; đủ trạng thái UI | Một khiếu nại/quyết định; tài khoản hạn chế vẫn gửi được. | 7 |
| APPEAL-02 | Validation/quyền và dữ liệu cho theo dõi khiếu nại; theo F07 | Tích hợp M14; đủ trạng thái UI | Chỉ người gửi xem; phân biệt đang chờ/chấp nhận/từ chối. | 7 |
| ADMIN-01 | Validation/quyền và dữ liệu cho tổng quan; theo F06 | Tích hợp A02; đủ trạng thái UI | Số liệu từ DB; điều hướng sang danh sách tương ứng, không biểu đồ giả. | 5 |
| USER-01 | Validation/quyền và dữ liệu cho quản lý người dùng; theo F08 | Tích hợp A03, A04; đủ trạng thái UI | USER bị từ chối tại API; không hiển thị hash mật khẩu. | 5 |
| USER-02 | Validation/quyền và dữ liệu cho cảnh báo và hạn chế; theo F08 | Tích hợp A04; đủ trạng thái UI | Không hạn chế admin trong v1; kiểm tra hiệu lực ở server mỗi hành động. | 7 |
| CONTENT-01 | Validation/quyền và dữ liệu cho quản lý nội dung; theo F06 | Tích hợp A05, A06; đủ trạng thái UI | Xem được nội dung ẩn có kiểm soát; không sửa lời văn người dùng. | 5 |
| CONTENT-02 | Validation/quyền và dữ liệu cho ẩn và khôi phục; theo F06 | Tích hợp A06, A09; đủ trạng thái UI | Không khôi phục nội dung tác giả đã xóa hoặc còn quyết định ẩn khác có hiệu lực. | 5 |
| MOD-01 | Validation/quyền và dữ liệu cho báo cáo và hàng đợi; theo F05 | Tích hợp A07, A08; đủ trạng thái UI | Gộp nguồn cùng nội dung/revision vào hồ sơ đang mở; giữ từng báo cáo. | 5 |
| MOD-02 | Validation/quyền và dữ liệu cho xử lý hồ sơ; theo F06 | Tích hợp A09; đủ trạng thái UI | Phát hiện cập nhật cạnh tranh; không áp dụng nhầm revision; mọi quyết định có audit. | 7 |
| APPEAL-ADMIN-01 | Validation/quyền và dữ liệu cho giải quyết khiếu nại; theo F07 | Tích hợp A10; đủ trạng thái UI | Giữ lịch sử cũ; chỉ gỡ tác động của quyết định bị đảo, không xóa các xử lý khác. | 7 |
| AUDIT-01 | Validation/quyền và dữ liệu cho xem nhật ký; theo F06 | Tích hợp A11; đủ trạng thái UI | Không có chức năng sửa/xóa audit trên UI; không ghi secret. | 5 |
| AI-01 | Validation/quyền và dữ liệu cho phân tích văn bản; theo F10 | Worker/rule + hiển thị admin | Lưu model, nhãn, điểm, revision; kết quả cũ không xử lý bản mới. | 6 |
| AI-02 | Validation/quyền và dữ liệu cho tác vụ và phục hồi lỗi; theo F10 | Worker/rule + hiển thị admin | Không mất nội dung khi AI lỗi; tác vụ thất bại được nhận diện và xử lý thủ công. | 6 |
| SPAM-01 | Validation/quyền và dữ liệu cho phát hiện spam; theo F10 | Worker/rule + hiển thị admin | Ghi rule/version; phân biệt với điểm AI; không tự khóa tài khoản. | 6 |
| EVAL-01 | Chuẩn bị bộ dữ liệu, gán nhãn, tách tập | Chạy đánh giá và phân tích lỗi, không chỉnh ngưỡng trên test | Tập đánh giá tách tập chỉnh ngưỡng; báo số mẫu, kết quả thật và lỗi. | 8 |

## Bộ kiểm thử tối thiểu
Đây là test specification, chưa chạy. Kết quả thực tế và trạng thái được để rõ Chưa chạy thay vì ghi Đạt giả.
| Test | Liên quan | Thao tác và dữ liệu | Kết quả mong đợi | Thực tế | Trạng thái |
|---|---|---|---|---|---|
| T01 | AUTH-01 | Đăng ký email chỉ khác chữ hoa/khoảng trắng | Báo trùng sau chuẩn hóa | Chưa chạy | Chưa chạy |
| T02 | AUTH-02 | Sai mật khẩu, USER vào API admin | Không tạo phiên sai; admin API từ chối USER | Chưa chạy | Chưa chạy |
| T03 | AUTH-04 | Logout rồi dùng credential cũ | Bị từ chối | Chưa chạy | Chưa chạy |
| T04 | POST-02 | USER A sửa bài USER B | Bị từ chối, DB không đổi | Chưa chạy | Chưa chạy |
| T05 | POST-01 | Bài rỗng, quá giới hạn, ảnh vượt giới hạn/giả định dạng | Validation từ backend; không lưu bài sai | Chưa chạy | Chưa chạy |
| T06 | POST-01 | Upload thành công rồi DB lỗi | Không mất bản soạn; asset orphan được quản lý | Chưa chạy | Chưa chạy |
| T07 | LIKE-01 | Hai yêu cầu thích đồng thời | Một quan hệ và bộ đếm đúng | Chưa chạy | Chưa chạy |
| T08 | POST-04, COMMENT-01 | Gọi trực tiếp bài/bình luận của bài ẩn bằng người khác | Không lộ nội dung/ảnh từ API | Chưa chạy | Chưa chạy |
| T09 | REPORT-01 | Báo cáo mình và báo cáo đang mở trùng | Từ chối đúng lý do | Chưa chạy | Chưa chạy |
| T10 | MOD-01 | Hai báo cáo/AI đồng thời cho cùng revision | Gộp một case mở, không mất source | Chưa chạy | Chưa chạy |
| T11 | AI-01, POST-02 | AI revision 1 trả về sau khi sửa revision 2 | Lưu revision 1, không áp nhầm bản mới | Chưa chạy | Chưa chạy |
| T12 | AI-02 | Provider timeout hoặc worker dừng khi PROCESSING | Thử lại hữu hạn/thu hồi lease, không mất bài | Chưa chạy | Chưa chạy |
| T13 | MOD-02 | Hai admin xử lý cùng version case | Một kết quả nhất quán; lần stale nhận conflict | Chưa chạy | Chưa chạy |
| T14 | CONTENT-02 | Sửa bài đang ẩn | Vẫn ẩn | Chưa chạy | Chưa chạy |
| T15 | USER-02 | Hạn chế user đang có phiên cũ | Đọc/khiếu nại được; ghi bị chặn ngay | Chưa chạy | Chưa chạy |
| T16 | USER-02 | Hạn chế hết hạn nhưng cron chưa chạy | Quyền được tính đúng theo thời gian | Chưa chạy | Chưa chạy |
| T17 | APPEAL-01 | Gửi cho decision của người khác hoặc gửi lần hai | Bị từ chối | Chưa chạy | Chưa chạy |
| T18 | APPEAL-ADMIN-01 | Chấp nhận appeal khi bài đã bị tác giả xóa | Không khôi phục; ghi kết quả và giữ lịch sử | Chưa chạy | Chưa chạy |
| T19 | APPEAL-ADMIN-01 | Hai hạn chế còn hiệu lực, đảo một | Hạn chế còn lại vẫn hiệu lực | Chưa chạy | Chưa chạy |
| T20 | PROFILE-05, REPORT-02 | Đọc DTO public và report của người khác | Không lộ email/hash/người báo cáo | Chưa chạy | Chưa chạy |
| T21 | POST-01 | Timeout response rồi retry cùng yêu cầu theo D07 | Không tạo bài/job lặp | Chưa chạy | Chưa chạy |
| T22 | AUDIT-01 | Ra quyết định thành công rồi xem audit | Actor/reason/time/target đúng; không secret | Chưa chạy | Chưa chạy |
| T23 | EVAL-01 | Tính metrics từ TP/FP/FN trên tập giữ riêng | Công thức đúng; ghi N/A nếu mẫu số 0 | Chưa chạy | Chưa chạy |
| T24 | PROFILE-03, POST-04 | Thử truy cập URL ảnh sau ẩn theo D03 | Đúng chính sách đã chốt, ghi rõ giới hạn | Chưa chạy | Chưa chạy |

## Đánh giá AI
Chuẩn bị đề xuất 200–300 mẫu tiếng Việt, có nội dung bình thường và các nhóm cần xem xét. 30–50 câu spike chỉ giúp chọn công cụ, không dùng để tuyên bố độ chính xác cuối. Ghi nguồn, cách gán nhãn, nhãn đa lớp/đa nhãn và số mẫu từng nhóm. Tách tập chỉnh ngưỡng và tập đánh giá trước khi chạy; tránh câu gần trùng qua hai tập. Spam tần suất dùng chuỗi sự kiện có tài khoản/thời gian, không chỉ câu độc lập.
Precision=TP/(TP+FP), Recall=TP/(TP+FN), F1=2PR/(P+R). Định nghĩa rõ positive từng nhóm, xử lý mẫu số 0 và báo per-class cùng macro nếu dùng. Nếu chỉ một người gán nhãn, nêu hạn chế; không gán trước chỉ tiêu 95%.

## Definition of Done
Dữ liệu đúng, API đúng quyền, UI nối nguồn đúng, lỗi có thông báo, test thực tế có kết quả, không phá chức năng liên quan, build liên quan pass, Git diff được xem và commit. Mock UI chỉ được ghi Hoàn thành UI mock, không đánh dấu feature tích hợp xong.
## Rủi ro và cách xử lý
| Rủi ro | Dấu hiệu | Hành động |
|---|---|---|
| AI không phù hợp tiếng Việt | Spike nhiều sai/không có quota | Quyết định D04 tuần 2, giữ adapter đổi provider |
| Thiếu thời gian | Trễ mốc cốt lõi quá một tuần | Giảm trang trí/biểu đồ; thay đổi phạm vi ảnh phải ghi rõ, không bỏ kiểm duyệt lõi âm thầm |
| AI coding sửa cấu trúc | Thay router/contracts khi làm UI | Diff, guard, task nhỏ; sửa có chọn lọc |
| Lệch API hai client | Mock và server khác fields | Chốt OpenAPI, adapter mapping, test contract |
| Lộ ảnh đã ẩn | URL cũ vẫn truy cập | D03 xác định access policy và giới hạn |
| Lỗi demo | Không có mạng/provider | Demo dữ liệu đã lưu có nhãn rõ, không giả lần gọi AI trực tiếp; chuẩn bị LAN/backup |

## Mẫu task giao Antigravity
Mã: [ID]. Mục tiêu: [một kết quả]. Đọc: 01, 02, luồng [Fxx], màn hình [Mxx/Axx], hợp đồng đã chốt. Được sửa: [paths]. Không thuộc phạm vi: [paths]. Tiêu chí: [assertions]. Nguồn dữ liệu: [API thật/mock rõ ràng]. Kết thúc: file thay đổi, lệnh kiểm tra thực sự đã chạy, kết quả, phần chưa làm. Không tự cập nhật snapshot để che thay đổi ngoài phạm vi.

## Cổng nghiệm thu bắt buộc
### G-A Lõi hoàn thành và có thể nâng cấp
- [ ] Tất cả 37 mục lõi trong 01 được nghiệm thu; T01–T24 có kết quả thực tế và minh chứng. Lỗi ảnh T24 phải đúng chính sách đã chốt D03, không ghi đạt giả.
- [ ] Luồng đăng nhập → đăng bài/ảnh → bình luận/thích → báo cáo → AI/admin xử lý → notice/khiếu nại chạy thật trên app/admin/MySQL.
- [ ] Test quyền, ownership, phiên hết hạn, tác vụ AI lỗi/retry, revision/concurrency đều đạt.
- [ ] Không còn lỗi chặn luồng, mất dữ liệu, hoặc lỗi truy cập trái quyền đã biết; lỗi nhỏ còn lại được ghi và đánh giá không cản nâng cấp.
- [ ] Build backend/web/mobile và các test liên quan đạt trên toolchain đã chốt; cài lại, backup/restore thử thành công.
- [ ] Báo cáo/đánh giá AI và demo lõi hoàn thành; commit/tag baseline core-v1.0, OpenAPI version và schema migration được ghi lại.
- [ ] Khi không có cấu hình/SDK chat, lõi vẫn build và chạy; không cần dịch vụ chat đang sống.
G-A là tiêu chí thực tế, không phải lời hứa tuyệt đối không có lỗi. Chưa đạt thì sửa lõi, chưa chuyển sang B. Không cần xin lại quyền làm từng task đã được giao trong phạm vi.

### G-B1 Chat cơ bản hoàn thành
CHAT-01…CHAT-07 hoạt động giữa hai client: text/ảnh, history, unread/read, retry/reconnect, membership, block/report. T25–T30, T41–T45 và kiểm thử hồi quy lõi đạt. Bật/tắt chat không làm feed/admin/auth lỗi. Không còn dữ liệu mock giả là thật.
### G-B2 Gọi thoại hoàn thành
CALL-01…CALL-04, T31–T40 và hồi quy lõi/chat đạt. Audio thật hai chiều, thời lượng đúng, busy/permission/network lỗi đúng. Chỉ cam kết foreground như 07; không giả hỗ trợ incoming nền.

## Giai đoạn B sau khi A ổn định
B là phần phải phát triển trong lộ trình tiếp theo, không bị loại. Không gắn ngày/hứa xong trong 9 tuần lõi. Sau G-A, đo spike và chia task để ước lượng thực tế; mọi thay đổi hạn nộp do người dùng quyết định.
| Task | Việc làm | Phụ thuộc | Đầu ra |
|---|---|---|---|
| B-01 | Đọc baseline, chốt phạm vi B1 và contract/migration | G-A | Danh sách tác động, điểm tích hợp, kế hoạch hồi quy |
| B-02 | Chọn/thử transport chat bằng hai client | B-01, D09/D10 | Kết quả thử thật, auth/reconnect rõ |
| B-03 | Hội thoại/member, text, ACK/idempotency, history | B-02 | CHAT-01/02 và phần history CHAT-03 |
| B-04 | Reconnect, read/unread, cleanup phiên | B-03 | CHAT-03/04 |
| B-05 | Block/report, ảnh private/upload/retry | B-03, D03 bổ sung/D11 | CHAT-05/06/07 |
| B-06 | UI M15/M16, điểm vào từ profile và regression | B-04/05 | G-B1 |
| B-07 | Spike audio, state, access media và busy | G-B1, D09 phần call | Quyết định gọi thoại, không đổi auth lõi |
| B-08 | M17–M19, audio/control/history, kiểm thử | B-07 | G-B2 |

Backlog C giữ ý tưởng chat nhóm, file tùy ý, voice message, video/gọi nhóm, nhóm cộng đồng, kết bạn/theo dõi, story. Chưa có task triển khai hoặc deadline; không tự làm khi chỉ được giao chat cơ bản.

## Kiểm thử bổ sung — toàn bộ Chưa chạy
| Test | Liên quan | Kết quả mong đợi |
|---|---|---|
| T25 | CHAT-01 | Mở hội thoại đồng thời hai chiều chỉ tạo một cặp |
| T26 | CHAT-02 | Người ngoài không đọc/gửi/subscribe bằng conversationId đoán được |
| T27 | CHAT-02 | Retry cùng clientMessageId chỉ có một tin; ACK sau lưu |
| T28 | CHAT-03/04 | Mất mạng/reconnect không mất/trùng hiển thị, read marker không giảm |
| T29 | CHAT-05, CALL-01 | Block/hạn chế chặn gửi và gọi cả hai chiều theo R12 |
| T30 | CHAT-06 | Admin chỉ xem snapshot tin được report, không đọc toàn lịch sử |
| T31 | CALL-01 | Hai yêu cầu gọi chéo chỉ có một call/slot active mỗi tài khoản |
| T32 | CALL-02 | Race accept/cancel/end có một state cuối, cleanup slot |
| T33 | CALL-03 | Từ chối micro không báo đang gọi thành công, có đường phục hồi |
| T34 | CALL-03 | Audio thật hai chiều; mute/loa hoạt động, không chỉ mock state |
| T35 | CALL-02/04 | Bận/offline/timeout khác nhau, không khóa slot vô hạn |
| T36 | CALL-03 | Mất mạng vượt timeout kết thúc; thời lượng không tính ringing |
| T37 | CALL-01/02 | Token/phiên hết hạn, block/suspend giữa cuộc gọi bị xử lý đúng |
| T38 | CALL-03 | Thử khác mạng kiểm tra giải pháp relay/provider, ghi giới hạn |
| T39 | CALL-04 | Người ngoài không xem lịch sử và metadata cuộc gọi |
| T40 | CALL-02 | App recipient đang đóng báo không khả dụng; không hứa push/ringing nền |

## Kiểm thử ảnh chat và hồi quy nâng cấp — Chưa chạy
| Test | Liên quan | Kết quả mong đợi |
|---|---|---|
| T41 | CHAT-07 | Chỉ thành viên được lấy ảnh; người ngoài/ID đoán bị từ chối theo policy private |
| T42 | CHAT-07 | Ảnh giả định dạng/quá 5 MiB bị chặn; lỗi upload không mất bản soạn |
| T43 | CHAT-07 | Upload thành công, gửi lỗi rồi retry không tạo tin trùng; orphan không xóa media đang dùng |
| T44 | CHAT-03/04 | Offline gửi tới người nhận hợp lệ vẫn lưu server; reconnect lấy đủ phần thiếu, không lệ thuộc socket delivery |
| T45 | Nâng cấp B1 | Tắt chat hoặc endpoint realtime lỗi: feed/auth/admin và quyết định kiểm duyệt vẫn hoạt động |
| T46 | Migration B | Chạy từ bản sao DB A lên B giữ số lượng và quan hệ dữ liệu lõi; rollback code không xóa tin mới |
| T47 | Phiên và trạng thái | Logout/switch account hủy subscription/cache riêng, không lộ tin tài khoản trước; không tạo nhiều listener khi đổi tab |
| T48 | Hợp đồng A | Client lõi đã phát hành vẫn đọc/ghi API cũ đúng; không payload breaking hoặc error schema đổi âm thầm |
| T49 | Giới hạn tài nguyên | Tải chat thử nghiệm không làm AI/feed bị cạn pool; ghi số client/cấu hình/latency thực tế |
| T50 | Realtime auth | Phiên revoked/hết hạn không tiếp tục subscribe/gửi/nhận; có kiểm tra theo vòng đời kết nối |

## Hồ sơ mỗi đợt nâng cấp
Ghi commit trước/sau, migration thêm, API/event schema, file ngoài module phải sửa, lệnh đã chạy, testcase kết quả, cách tắt feature và khôi phục. Không dùng reset DB hoặc sửa migration cũ để sửa bug nâng cấp. Xem checklist chi tiết ở 08.
