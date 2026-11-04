# Quy tắc làm việc Cirvia
Đọc README.md, project/docs/ARCHITECTURE.md, project/docs/CHANGE-POLICY.md và AGENTS.md gần file cần sửa trước khi làm.
- Giữ Flutter Android, Vue 3/Vite/PrimeVue 4, Spring Boot REST, MySQL. Không thay bằng React, Thymeleaf hay Firebase.
- Khi nhiệm vụ là UI: chỉ sửa presentation, component và style trong vùng cho phép. Không đổi API, database, auth, router, model, repository, package, lockfile, CI, rule hoặc script kiểm tra.
- Nếu task giao thay đổi nghiệp vụ/kiến trúc: trình bày tác động và thực hiện đúng phạm vi người dùng đã giao; không áp dụng hạn chế UI một cách máy móc.
- Không gọi Axios/fetch trực tiếp trong Vue view/component; không gọi HTTP trực tiếp trong Flutter screen/widget. Dùng composable/controller được inject repository.
- Không giả endpoint hoặc JSON rồi coi đó là hợp đồng thật. Dữ liệu mẫu phải nằm trong mock repository và chỉ dùng chế độ mock rõ ràng.
- Backend quyết định quyền. Route guard và ẩn nút chỉ phục vụ trải nghiệm.
- Không đưa API secret vào frontend, Dart, Git hoặc log. Không dùng localStorage như mặc định lưu bí mật xác thực; thiết kế phiên phải được chốt trước.
- Không sửa/xóa file ngoài nhiệm vụ, không nâng dependency trong task UI, không viết lại cả app để đổi một màn hình.
- Dùng component PrimeVue sẵn có; Flutter dùng widget theme chung. Không duplicate design token.
- Không viết business logic trong UI, controller HTTP hoặc entity getter.
- Kết thúc nêu file đổi, kiểm tra thực sự đã chạy, lỗi và phần chưa hoàn thành. Không báo build pass khi chưa chạy.
- Không sửa rule/guard hay tạo lại snapshot để vượt kiểm tra. Không dùng git reset --hard, clean -fd hoặc force push trong task UI.
