# Cirvia — hoàn tất cấu hình và kiểm thử FCM T31.10

> T32 đã được chủ dự án phê duyệt, gồm một lần build Debug và cài cùng APK lên hai emulator online. Hướng dẫn/bằng chứng hiện tại: [T32_FCM_TWO_EMULATOR_E2E.md](../testing/T32_FCM_TWO_EMULATOR_E2E.md). Các giới hạn không build/dừng trước T32 trong bản verification bên dưới chỉ áp dụng cho lượt T31.10 lịch sử. Flutter hiện thử Firebase theo mặc định khi có config; vẫn phải opt-in và cấp permission. `FCM_ENABLED=false` dùng khi chủ động tắt.

> T32 hoàn tất ngày 21/11/2026: **6/6 ca FCM bắt buộc LIVE_PASS**, có Android card và tap thật, cùng APK cài cả A/B; cold launch A cũng PASS. Credential path ngoài repo do chủ dự án chỉ định đã xác thực và gửi thật. Không cần tạo Firebase project/key lại. Xem [release readiness T32](../testing/T32_RELEASE_READINESS.md).

Các mục 1–7 bên dưới ghi **trạng thái T31.10 lịch sử ngày 21/11/2026 (UTC+07)**, được giữ để đối chiếu [verification cũ](../testing/T31_10_FCM_VERIFICATION_REPORT.md). Các dòng thiếu project/JSON/credentials, APK cũ hoặc chưa được build không phải trạng thái T32 hiện tại. Bằng chứng nhận push thật mới nằm trong các báo cáo T32 phía trên.

## 1. Cấu hình thực tế và phần còn thiếu

| Thành phần | Kết quả kiểm tra |
|---|---|
| Android applicationId/namespace | **`vn.cirvia.cirvia_mobile`** ở cả Groovy và Kotlin |
| Benchmark | Chỉ khi bật Gradle property `task20Benchmark=true`, package thành `vn.cirvia.cirvia_mobile.benchmark`; không dùng variant này cho lượt FCM thông thường |
| Gradle được ưu tiên | `mobile/android/settings.gradle` và `mobile/android/app/build.gradle`. Flutter SDK đang cài ưu tiên Groovy khi có cả hai đuôi; AGP **8.11.1**, Kotlin **2.3.10**, wrapper **8.14.3**, Java 17 |
| Bản Kotlin cùng thư mục | AGP 9.1.0/Kotlin 2.4.0; không phải bộ mặc định đang được ưu tiên. Không xóa/chuyển DSL hoặc nâng phiên bản trong verification |
| Google Services | Đã bổ sung khai báo **4.4.4** và apply có điều kiện vào hai file Groovy; trước đó chỉ có ở Kotlin |
| Flutter | `firebase_core 5.2.0`, `firebase_messaging 17.1.0`; `Firebase.initializeApp()` lấy Android resources, không truyền FirebaseOptions |
| Android manifest | Có `POST_NOTIFICATIONS`, icon `ic_stat_cirvia`, auto-init/Analytics mặc định tắt; giữ opt-in hiện có |
| `mobile/android/app/google-services.json` | **Thiếu**; cả file riêng debug/release cũng chưa có |
| Firebase Project | Chủ dự án xác nhận **chưa có**, cần tạo mới theo mục 2 |
| Backend local | `backend/.env.local` có tồn tại nhưng chưa đặt ba biến FCM; Run Configuration `cirvia` và môi trường agent được kiểm cũng chưa đặt chúng |
| Admin credentials | Chưa có **đường dẫn được cấu hình**. Không kết luận rằng máy không có key ở một thư mục khác; không quét ổ đĩa tìm secrets |
| APK hiện có | `mobile/build/app/outputs/flutter-apk/app-debug.apk`, 20/11/2026 21:38:51; đọc DEX không thấy plugin Flutter Firebase Messaging hay lớp FirebaseMessaging native |
| Hai AVD có sẵn | **Phone**, **Pixel_10_Pro_XL**, cùng image `android-37.0/google_apis_playstore/x86_64`, `PlayStore.enabled=true` |
| ADB lúc kiểm tra | Không có thiết bị kết nối; metadata AVD chưa chứng minh Google Play services đang hoạt động |

Không cần tự tạo `firebase_options.dart`, `.firebaserc`, `firebase.json`, Firebase CLI hoặc chạy FlutterFire CLI cho đường khởi tạo Android hiện tại. Không cần bật Firebase Auth, Firestore, Realtime Database, Storage, APNs hay Web VAPID. Firebase chỉ vận chuyển push; JWT/MySQL/REST/WebSocket Cirvia tiếp tục quản lý tài khoản và dữ liệu.

## 2. Thao tác Firebase Console của chủ dự án

1. Bạn đã xác nhận chưa có project. Mở [Firebase Console](https://console.firebase.google.com/), đăng nhập Google account quản lý Cirvia, chọn **Create a project/Add project**. Đặt tên hiển thị, ví dụ **Cirvia**; kiểm **Project ID** được đề xuất vì ID phải duy nhất. Với các lựa chọn tùy chọn, không cần bật Google Analytics để làm FCM. Chọn **Create project**, đợi tạo xong rồi **Continue**. Ghi lại **Project ID** trong **Project settings → General**; không dùng tên hiển thị hoặc Project number thay thế. Tài liệu [tạo/quản lý Firebase project](https://firebase.google.com/docs/projects/learn-more).
2. Vào **Project settings → General → Your apps → Add app → Android**. Nhập package chính xác **`vn.cirvia.cirvia_mobile`**, phân biệt hoa thường. Nếu app này đã tồn tại, dùng lại app đó. Không đổi applicationId của Cirvia để khớp một app Firebase đăng ký nhầm.
3. Tải file **`google-services.json`**, giữ đúng tên, đặt tại **`mobile/android/app/google-services.json`**. Không đặt service-account key ở đây, không để tên `google-services (2).json`, không chỉ đặt trong `src/debug` vì điều kiện apply hiện kiểm file ở gốc app module.
4. Trong JSON, đối chiếu `project_info.project_id` với Project ID và ít nhất một `client[].client_info.android_client_info.package_name` với package ở trên. Đây là metadata ứng dụng, không phải private key. Cirvia vẫn ignore file theo yêu cầu của chủ dự án. [Hướng dẫn Android và file cấu hình chính thức](https://firebase.google.com/docs/android/setup).
5. Vào **Project settings → Cloud Messaging** và kiểm **Firebase Cloud Messaging API (V1)** được bật cho đúng project; nếu chưa bật, mở Google Cloud Console của project đó và bật API. Backend dùng Admin SDK/HTTP v1, không dùng Legacy server key. [FCM HTTP v1](https://firebase.google.com/docs/cloud-messaging/send/v1-api).

## 3. Admin SDK credentials cho Backend

1. Tại **Project settings → Service accounts → Firebase Admin SDK**, tạo/tải private-key JSON bằng **Generate new private key**; hoặc dùng service account gửi FCM riêng do bạn quản lý trong Google Cloud IAM. Nếu tổ chức cấm tạo key, cần thống nhất phương án xác thực khác; không thay bằng key giả hay đưa key vào Dart.
2. Account gửi cần quyền **`cloudmessaging.messages.create`** trên project đích. Một predefined role phù hợp là **Firebase Cloud Messaging API Admin — `roles/firebasecloudmessaging.admin`**. Chỉ cấp quyền còn thiếu; không cần cấp Editor/Owner chỉ để thử push. `roles/firebasenotifications.admin` là role khác, không phải quyền gửi HTTP v1 này. [Danh sách IAM chính thức](https://docs.cloud.google.com/iam/docs/roles-permissions/firebasecloudmessaging).
3. Lưu key **ngoài repository**, ví dụ đường dẫn do bạn tự chọn `E:/CirviaSecrets/firebase-adminsdk.json`. Đây là ví dụ vị trí, không phải file đã được tạo. Hạn chế quyền đọc file cho người/chương trình chạy Backend; không gửi JSON/private key qua chat hoặc đưa vào tài liệu/Git.
4. Đặt ba biến dưới đây cho **process Backend thực sự**. Cách thuận tiện là bổ sung đúng ba dòng vào `backend/.env.local` hiện có, giữ các cấu hình khác. Mẫu dưới đây có placeholder, phải thay bằng Project ID và đường dẫn thật trước khi bật:

```properties
CIRVIA_FCM_ENABLED=true
CIRVIA_FCM_PROJECT_ID=<PROJECT_ID_THAT>
GOOGLE_APPLICATION_CREDENTIALS=E:/CirviaSecrets/firebase-adminsdk.json
```

`backend/.env.local` được `application.yml` import khi **không dùng profile test**; đây là file Java properties: không `export`, không dấu nháy quanh giá trị, dùng **dấu `/`** trong đường dẫn Windows. Không copy nguyên `.env.example` đè lên file local. Có thể đặt ba biến trong **IntelliJ → Run/Debug Configurations → cirvia → Environment variables** thay cho file; tránh để các nguồn có giá trị trái nhau. Biến của IDE/process và tham số `--app.push.*` có thể ghi đè file. `setx`/biến ở một terminal khác không đổi process Backend đã chạy.

**Chi tiết theo đúng code Cirvia:** `FirebasePushGateway` hiện gọi `GoogleCredentials.fromStream()` từ file tại đường dẫn trên, không tự gọi `getApplicationDefault()`. Chỉ chạy `gcloud auth application-default login` mà không có đường dẫn phù hợp sẽ chưa bật gateway. Service-account JSON và `google-services.json` là hai file khác nhau; không hoán đổi. [Admin SDK setup](https://firebase.google.com/docs/admin/setup).

5. Khởi động lại Backend theo Run Configuration đang dùng, port phát triển **8888**. Trong REST client cục bộ, dùng phiên Cirvia hợp lệ gọi **GET `http://localhost:8888/api/v1/push/status`**. Không lưu JWT vào collection công khai, URL, command history hoặc gửi JWT cho agent. Kỳ vọng:

```json
{"schemaReady": true, "deliveryConfigured": true}
```

Đây là **kết quả kỳ vọng**, chưa phải response live đã đo. `schemaReady` kiểm các bảng push; `deliveryConfigured` chỉ cho biết FirebaseApp đã khởi tạo, **chưa chứng minh key có IAM hợp lệ, API được bật, mạng thông hoặc thiết bị nhận push**. Không cần migration mới: DB chính hiện ở V20 và ba bảng push đã có.

## 4. Bản Android và hai emulator

1. Trong Android Studio **Device Manager**, khởi động hai AVD **Phone** và **Pixel_10_Pro_XL** hiện có. Không cần tạo lại image, wipe data hay cài lại emulator. Kiểm mạng và Google Play services trên từng máy. [Điều kiện Android/Google Play services của FCM](https://firebase.google.com/docs/cloud-messaging/flutter/get-started).
2. Kiểm lại ID thật bằng lệnh chỉ đọc:

```powershell
$cirviaAdb = 'C:/Users/ADMIN/AppData/Local/Android/sdk/platform-tools/adb.exe'
& $cirviaAdb devices -l
```

`emulator-5554`/`emulator-5556` chỉ dùng nếu xuất hiện ở trạng thái `device`; không giả định tên AVD tương ứng một serial cố định. Có thể dùng `adb -s <SERIAL_THAT> shell pm path com.google.android.gms` để kiểm package Google Play services, không thu thập token hay dump dữ liệu ứng dụng.

3. **APK cũ chưa có Firebase Messaging, cần bản Android được build với cấu hình mới. Agent chưa được phép và không chạy Android build/run/clean.** Sau khi bạn tự thực hiện hoặc cho phép bước build, thêm vào Flutter Run Configuration, giữ các tham số cần thiết đang có:

```text
--dart-define=FCM_ENABLED=true
--dart-define=DATA_MODE=api
--dart-define=API_BASE_URL=http://10.0.2.2:8888/api/v1
```

Đây là **tham số cấu hình**, không phải lệnh đã chạy. `FCM_ENABLED` là hằng compile-time; đặt biến môi trường runtime, copy JSON sau build hoặc hot reload không bổ sung Firebase native resources/plugin vào APK cũ. Không cần clean hoặc xóa `mobile/build`. Dùng bản được chuẩn bị theo cấu hình trên trên cả hai emulator. `10.0.2.2:8888` là Backend trên máy host, không phải Firebase endpoint.

4. Đăng nhập **hai tài khoản thật được phép dùng kiểm thử**, gọi là A và B. Dùng quan hệ bạn bè đã có, hoặc thao tác kết bạn thật nếu cần Chat. Không INSERT thông báo/token mẫu vào DB chính. Trên mỗi máy mở **Cài đặt → Thông báo đẩy**, bật và cho phép thông báo Android 13+. Kiểm cả quyền ứng dụng và notification channel trong Android Settings nếu không thấy card.
5. App phải hiện **“Đã đăng ký nhận thông báo trên thiết bị này.”** sau PUT 204. Không copy FCM token ra màn hình/log/chat; SDK tự gửi token trong body API đã xác thực. Bật switch hoặc `deliveryConfigured=true` riêng lẻ chưa đủ để tuyên bố đã nhận push.

## 5. Vòng đời token và cách xác minh

| Tình huống | Hành vi code/API và bằng chứng cần quan sát |
|---|---|
| Login + opt-in + OS cho phép | SDK lấy token; PUT `/api/v1/push/devices/{installationUUID}`, body chỉ có `token`, trả 204. Server tự lấy owner/session từ JWT, không nhận `userId` từ client |
| Đồng bộ lại cùng token/phiên | Cập nhật đăng ký idempotent; không tăng generation khi identity không đổi |
| SDK refresh token hoặc resume | Listener/resume đồng bộ lại; token mới thay đăng ký của cùng installation, generation đổi khi identity đổi. Chưa quan sát refresh SDK thật trong lượt này |
| Nhiều máy cùng tài khoản | Mỗi installation có đăng ký riêng; không ghi đè máy còn lại |
| Tắt push | SDK tắt auto-init/delete token, DELETE registry đúng owner/session; nếu mạng lỗi app phải báo chưa xác nhận thu hồi |
| Logout/revoke phiên | Backend thu hồi đăng ký phiên; worker kiểm lại phiên trước gửi; Flutter xóa SDK token khi rời tài khoản |
| A → B trên cùng máy | Token/installation không còn phục vụ A; B đăng ký bằng JWT của B. DELETE từ phiên cũ A không thu hồi đăng ký mới của B; tap có recipient A không mở dữ liệu khi đang là B |
| FCM UNREGISTERED | Chỉ vô hiệu token-generation tương ứng; không vô hiệu token mới thay thế |

Để kiểm read-only trong MySQL client cục bộ, chỉ dùng tổng hợp sau; không SELECT `raw_token`, `token_hash`, `session_hash` hoặc xuất backup/token ra báo cáo:

```sql
SELECT user_id, enabled, generation, COUNT(*) AS devices
FROM push_device_tokens GROUP BY user_id, enabled, generation;

SELECT status, last_code, COUNT(*) AS deliveries
FROM push_deliveries GROUP BY status, last_code;
```

Lần kiểm hiện tại: **0 registry, 0 event, 0 delivery** trên DB chính. Ràng buộc và mock test đã kiểm owner/session; chưa có bằng chứng đăng ký device token thật. Không sử dụng một chuỗi token bịa để làm các số đếm tăng.

## 6. Ma trận live giữa A và B — chưa chạy

Dùng hành động người dùng thật qua Cirvia; không tạo row bằng SQL, không dùng Firebase Console message tùy ý thay cho sự kiện Cirvia khi kiểm navigation. Chọn tin nhắn mới, chưa đọc; worker có thể bỏ push nếu người nhận đã đọc nội dung trước khi gửi.

| ID | Thao tác | Kết quả cần xác nhận |
|---|---|---|
| L01 | B mở app ở foreground, A gửi tin text | Tin được lưu/hiện theo Chat; FCM hint refresh list/count từ Backend; **không yêu cầu card OS ở foreground**, không tăng badge hai lần |
| L02 | B về Home, A gửi tin mới, B chưa đọc | Có card OS preview **“Bạn có tin nhắn mới”**, không có body/media URL; chạm mở đúng conversation của A/B |
| L03 | B đóng bình thường, A gửi tin mới, chạm card | Khởi động nguội, đợi session/navigator, resolve event từ Backend rồi mở đúng conversation. Kiểm process đã kết thúc trước khi ghi kết quả terminated; swipe recent không luôn đồng nghĩa process đã chết |
| L04 | Đăng xuất/phiên hết hạn trước khi chạm card | Không lộ nguồn, cần login hợp lệ; chỉ pending cold tap với recipient phù hợp mới được resolve, lỗi/phiên sai phải phục hồi an toàn |
| L05 | A gửi ảnh, video, voice, Shared Post | Background nhận preview chung; chạm mở Chat, card/media theo quyền hiện tại; mỗi subtype ghi kết quả riêng |
| L06 | A reply Story của B | Một private message trong Chat hiện có; tap mở conversation. Story hết 24h/ẩn/không có quyền không trả media; không dùng push để mở lại media cũ |
| L07 | A kết bạn/comment/reaction vào nội dung B được phép xem | Event đúng người nhận, không self-notify; comment/reaction tới Post Detail/bình luận; Friends tới inbox hiện có |
| L08 | Đổi/gỡ reaction và retry thao tác | Grouping/idempotence đúng; số unread lấy REST, không đếm theo số lần nhận FCM |
| L09 | Nguồn bị ẩn/xóa hoặc chặn giữa hai tài khoản trước tap | Backend resolve/tải nguồn từ chối; app báo không còn khả dụng, không mở nội dung cũ |
| L10 | B từ chối permission/tắt push | Không đăng ký mới khi denied; registry thu hồi đúng scope; in-app Notifications/Chat vẫn hoạt động |
| L11 | B logout rồi login A trên cùng máy | Không phát sự kiện B mới cho máy đang là A; chạm card B cũ không mở nguồn của B |
| L12 | Cùng A đăng nhập trên hai emulator, bật push | Hai registry riêng; cả hai đủ điều kiện nhận push; opt-out một máy giữ máy còn lại |
| L13 | Mất mạng/reconnect hoặc token refresh SDK thật | Core action vẫn lưu; retry có giới hạn; sync token/permission khi resume. Ghi riêng thời gian chờ và điều kiện mạng |
| L14 | Admin thực hiện HIDE/RESTORE hoặc duyệt appeal thật trong DB kiểm thử | Chỉ quyết định Admin tạo push; không dùng AI flagged. Tap tới quyết định của đúng chủ. Không thay đổi nội dung thật chỉ để tạo notification thử |
| L15 | Android Force stop từ Settings | Không coi đây là đóng bình thường; mở app thủ công lại trước khi kiểm nhận tiếp. FCM không cam kết giao khi force-stop |

Mỗi ca ghi **PASS/FAIL/BLOCKED**, emulator serial, account alias, trạng thái app, thời gian gửi/nhận, trạng thái delivery và đích navigation. Chỉ chụp UI đã che dữ liệu riêng; không lưu token/JWT hoặc key. `SENT` chỉ có nghĩa FCM đã chấp nhận gửi, **không chứng minh Android đã hiển thị hay người dùng đã mở**. Card đã được FCM chấp nhận trước logout/block không thể thu hồi chắc chắn; preview chung và kiểm quyền khi tap vẫn cần thiết.

Policy foreground/background/cold tap và giới hạn force-stop dựa trên [tài liệu nhận thông báo Flutter chính thức](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages). FCM best-effort, còn phụ thuộc mạng, permission, Google Play services và hạn chế nền của thiết bị.

## 7. Xử lý khi chưa nhận push

| Triệu chứng | Kiểm đúng tầng |
|---|---|
| App báo chưa cấu hình | Bản Android có `FCM_ENABLED=true` và native Firebase plugin/resources chưa; JSON đúng package và nằm ở gốc app module chưa. Không sửa bằng mock token |
| `deliveryConfigured=false` | Process Backend có ba biến đúng chưa, file credentials đọc được/hợp lệ chưa; restart sau đổi config. Gateway cố ý không ghi nội dung lỗi credentials ra log |
| App chưa đăng ký | Permission/opt-in, Google Play services/mạng, REST emulator → host 8888 và JWT hợp lệ; PUT phải 204 |
| Có token nhưng không event | Kiểm hành động nguồn thật, recipient, self/block/quyền và grouping; không INSERT event để vượt kiểm tra |
| Event có nhưng chưa gửi | Worker/DB schema/phiên còn active, nguồn còn xem được, tin chưa đọc, registration đã có lúc tạo event; push không backfill thiết bị đăng ký sau sự kiện |
| `DEAD/PERMANENT` | Kiểm project đích/JSON sender, API và IAM. Không bật retry vô hạn hoặc xuất provider response có dữ liệu nhạy cảm |
| `UNREGISTERED` | App sync lại token SDK thật; token-generation cũ được vô hiệu |
| `SENT` nhưng không card | Foreground theo policy không tạo card; nếu background kiểm permission/channel, mạng/GMS/battery/force-stop. Backend accepted không đồng nghĩa receipt |
| Có card nhưng tap không mở | Login đúng recipient, phiên còn hiệu lực, nguồn còn quyền xem và GET `/push/events/{id}` được phép; không điều hướng bằng URL tự nhập vào payload |

Dừng sau T31.10. Không thực hiện T32, áp dụng migration vào DB chính, Android build/clean/run hoặc ghi thông báo thử vào DB chính trong lượt verification này.
