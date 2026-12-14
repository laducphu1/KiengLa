# Kiểng lá (tên tạm) – mốc M0 đến M4

Ứng dụng quản lý bộ sưu tập kiểng lá. Flutter + Bloc + Firebase, theo tab
"Kế hoạch kỹ thuật" và "Kế hoạch GĐ1" trong PRD.

## Cấu trúc

```
app/                      Ứng dụng Flutter (iOS + Android)
  lib/domain/             Lớp miền, Dart thuần: mô hình, logic, giao diện repository
  lib/data/               Firestore, bộ nhớ tạm, chuyển đổi dữ liệu
  lib/presentation/       Bloc/Cubit + màn hình
  lib/app/                Môi trường dev/prod, khởi động
  lib/firebase/           Cấu hình Firebase theo môi trường (tạm, xem bên dưới)
firebase/                 Quy tắc bảo mật Firestore/Storage, chỉ mục, test quy tắc
firebase/functions/       Cloud Functions (TypeScript): thời tiết, quy tắc, bản tin
shared/fixtures/          Dữ liệu mẫu dùng chung cho test Dart và TypeScript
.github/workflows/ci.yml  Phân tích mã, test Flutter, test quy tắc, test Cloud Functions
```

Dữ liệu Firestore: `users/{uid}/{plants|spaces|shelves|careEvents|schedules|fertilizerTypes|devices}/{id}`.
Bản tin (`users/{uid}/digests`), thời tiết (`weather`) và quy tắc (`rules`) chỉ do
Cloud Functions ghi (từ M4).

## Chạy ngay, chưa cần Firebase

```bash
cd app
flutter run              # bản dev; chưa cấu hình Firebase thì dùng bộ nhớ tạm
flutter test             # 135 test
flutter analyze
```

Bản dev chưa cấu hình Firebase lưu dữ liệu trong bộ nhớ, mất khi tắt ứng dụng.
Bản prod (`flutter run -t lib/main_prod.dart`) từ chối chạy khi chưa cấu hình,
để dữ liệu thật không bao giờ rơi vào bộ nhớ tạm.

## Test quy tắc bảo mật

```bash
cd firebase
npm ci
npm run test:rules       # cần Java 21 trở lên
```

Máy chỉ có Java 17 thì chạy tạm bằng CLI v13:
`npx firebase-tools@13 emulators:exec --only firestore,storage --project demo-kiengla "node --test tests/rules.test.js"`

## Việc M0 còn lại (cần tài khoản của bạn)

- [x] Bundle ID: `com.wehappi.kiengla` (iOS và Android), tên hiển thị "Kiểng lá".
- [x] Dự án dev `kiengla-dev` (gói Spark): app iOS đã đăng ký; Firestore `asia-southeast1`
      với quy tắc và chỉ mục đã triển khai; Auth bật Ẩn danh, Email/mật khẩu, Google
      (khai trong `firebase/firebase.json`, triển khai bằng `firebase deploy --only auth -P dev`).
- [ ] Dự án prod; bật gói Blaze và **đặt cảnh báo ngân sách mức thấp** khi cần Storage
      và Cloud Functions.
- [ ] Đăng ký app Android trong `kiengla-dev` (cần SHA-1 cho Google Sign-in) rồi chạy lại
      `flutterfire configure`.
- [ ] Cài `firebase-tools` và `flutterfire_cli`, rồi tạo cấu hình (ghi đè tệp tạm):
      ```
      flutterfire configure --project=<id-dev>  --out=lib/firebase/firebase_options_dev.dart
      flutterfire configure --project=<id-prod> --out=lib/firebase/firebase_options_prod.dart
      ```
- [ ] Điền ID dự án vào `firebase/.firebaserc`, rồi triển khai quy tắc và chỉ mục:
      `firebase deploy --only firestore,storage -P dev` (sau đó `-P prod`).
- [ ] Crashlytics và Analytics: thêm `firebase_crashlytics`, `firebase_analytics` và
      cấu hình native theo hướng dẫn FlutterFire (cần dự án Firebase thật).
- [ ] Thông báo đẩy (đã có `firebase_messaging` trong mã từ M4): trong Xcode bật
      capability **Push Notifications** và **Background Modes > Remote notifications**
      cho Runner; tải APNs key từ Apple Developer lên Firebase; gửi thử từ Firebase Console.
- [ ] Đưa mã lên GitHub riêng tư để CI chạy.

## Đăng nhập

Lần mở đầu có màn đăng nhập: **Tiếp tục với Google**, hoặc **email/mật khẩu** (Tạo tài khoản, Đăng nhập, Quên mật khẩu). **Bỏ qua** thì dùng tài
khoản ẩn danh như trước. Đang ẩn danh mà tạo tài khoản (Cài đặt › Dữ liệu › Đăng nhập)
thì tài khoản mới được nối vào tài khoản ẩn danh, giữ nguyên cây và nhật ký; đăng nhập
vào tài khoản đã có từ trước thì chuyển sang dữ liệu của tài khoản đó.

- Giao diện (thiết kế trên canvas "Kiểng lá – Đăng nhập"): lần đầu mở, nửa trên nền `#173A19` với lá của logo nối tiếp splash, nửa dưới chỉ có hai lựa chọn Google / email. Chọn email mới mở ô nhập, với nút chuyển Đăng nhập / Tạo tài khoản. Lỗi hiện ngay dưới ô nhập; nút bị khoá có dòng nói còn thiếu gì; quên mật khẩu hiện thẻ "Đã gửi thư". Mở từ Cài đặt thì là trang thường "Giữ dữ liệu bằng tài khoản", mặc định ở Tạo tài khoản.
- Mã: `lib/data/firestore/firebase_auth_repository.dart`, `lib/presentation/auth/login_page.dart`.
- iOS: `Info.plist` có URL scheme `REVERSED_CLIENT_ID` và `GIDClientID` cho Google. Đổi dự
  án Firebase thì cập nhật hai giá trị này.
- Không có đăng nhập bằng số điện thoại (đã bỏ).
- CocoaPods: chạy với `LANG=en_US.UTF-8` (thư mục có ký tự tiếng Việt làm CocoaPods lỗi mã hoá).

## App icon

Hướng D2: lá tim kiểu Philodendron, đốm nửa trăng kem, nghiêng nhẹ, trên nền xanh rừng `#173A19`. Các hướng khác nằm trên canvas thiết kế "Kiểng lá – Ý tưởng app icon".

- Hình gốc vẽ bằng code trong `app/tool/make_app_icon.py` (chỉ cần Pillow), ra `app/assets/icon/`: icon nền đặc cho iOS, lớp lá trong suốt cho icon adaptive của Android, và bản một màu cho icon theo chủ đề (Android 13+).
- Đổi icon: sửa script, chạy `python3 tool/make_app_icon.py` rồi `dart run flutter_launcher_icons` trong `app/`.
- Sau khi chạy flutter_launcher_icons, xem lại `project.pbxproj`: bản 0.14.4 ghi nhầm `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = AppIcon`, cần hoàn tác dòng đó.

## Màn khởi động (splash)

Thiết kế trên canvas "Kiểng lá – Splash screen": lá D2 ở giữa nền `#173A19`, trùng nền app icon nên lúc mở app icon như phóng to thành splash.

- Splash tĩnh của iOS/Android do `flutter_native_splash` sinh từ `app/assets/splash/` (cũng do `tool/make_app_icon.py` vẽ). Đổi thì chạy `dart run flutter_native_splash:create` trong `app/`.
- Lệnh đó viết lại toàn bộ `ios/Runner/Info.plist` (đổi thụt lề, thêm `UIStatusBarHidden`): hoàn tác file này, chỉ giữ thay đổi mình chủ ý. `UIStatusBarStyleLightContent` trong `Info.plist` là để chữ thanh trạng thái sáng trên splash.
- Khi Flutter chạy, `SplashLoading` (`lib/presentation/session/splash_loading.dart`) thay cho vòng xoay lúc chờ đăng nhập và tải cài đặt: cùng nền, cùng ảnh lá ở đúng giữa nên không xê dịch. Chờ quá 1 giây mới hiện thêm tên app, thanh tiến trình và "Đang mở vườn của bạn…".

## Kiểm tra tiêu chí "Xong khi" của M0

1. Cấu hình Firebase dev, chạy trên iPhone và máy Android.
2. Vào **Cài đặt › Bản dev › Chẩn đoán**: thấy "Firebase (dev)" và một ID người dùng ẩn danh.
3. Bật chế độ máy bay, bấm **Ghi bản ghi thử**: số đếm tăng ngay.
4. Tắt chế độ máy bay: bản ghi xuất hiện trong Firestore Console.

## M1: hồ sơ cây và bộ sưu tập

- **Thêm cây (S5):** nút + ở giữa thanh điều hướng. Ba trường bắt buộc: ảnh (nút Chụp ảnh /
  Thư viện ngay trong ô ảnh), tên dòng (gõ tự do, gợi ý tên đã dùng kèm số cây đang có),
  ngày mua (chip Hôm nay / Hôm qua / Chọn ngày…, không được sau hôm nay). Nút Lưu bị khoá
  thì nói còn thiếu gì. Người bán, giá, tên khoa học, ghi chú nằm trong "Thêm chi tiết".
- **Đặt ở đâu khi thêm:** chọn một vùng (hoặc phần còn lại của không gian) hay "Để sau".
  Cây được đặt lên sơ đồ ở điểm xa các chậu và kệ đã có (`domain/logic/quick_place.dart`);
  chỉnh vị trí chính xác sau trong Không gian. Màn Sửa cây không đổi chỗ đặt.
- **Mã ID hiện trước khi lưu** ("Mã sẽ là KL-0013"). Lưu xong, tấm "Đã lưu" hiện mã to để
  ghi lên thẻ chậu, với Xong / Thêm cây khác (giữ ngày mua và chỗ đặt) / Xem hồ sơ cây.
- **Ảnh:** image_picker thu nhỏ khi chọn; xử lý trên isolate ra ảnh chính (cạnh dài 1600 px)
  và ảnh nhỏ (400 px). Ghi ra máy trước, `UploadQueue` tải lên Storage, thử lại khi lỗi,
  giữ hàng đợi qua các lần mở app. Máy mới chưa có ảnh thì tải về rồi lưu lại.
- **Quyền riêng tư ảnh:** xoá toàn bộ EXIF (gồm vị trí GPS) trước khi lưu và tải lên.
- **Ô tên dòng, tên khoa học, người bán:** tắt tự sửa chính tả (iOS từng đổi
  "clarinervium" thành "clarinet I'm" khi thử trên simulator).
- **Bộ sưu tập (S2):** lưới thẻ có tên dòng, tháng mua, thời gian đã nuôi; tìm theo tên,
  mã, người bán (không phân biệt dấu); lọc Đang nuôi / theo không gian / Chưa đặt / Không còn nuôi.
- **Hồ sơ cây (S3):** xem, sửa, đánh dấu đã chết hoặc đã bán/tặng (giữ hồ sơ), xoá hẳn (có xác nhận).

Giới hạn đã biết: xoá ảnh lúc mất mạng thì tệp trên Storage còn lại (dọn ở M5);
ảnh tải về từ Storage chưa có bộ nhớ đệm trên đĩa riêng ngoài thư mục ảnh của ứng dụng.

## M2: không gian, vùng, kệ, thiết lập lần đầu

- **Thiết lập lần đầu (S6):** thành phố (bắt buộc, mặc định Huế), giờ bản tin (mặc định 17:00),
  không gian đầu tiên, vẽ phần có mái che; mọi bước trừ thành phố bỏ qua được.
  Cài đặt lưu ở tài liệu `users/{uid}`. Quyền thông báo chưa xin, để M4.
- **Không gian (S4):** chọn/tạo/sửa/xoá không gian; ba hình dạng khung (ngang dài, gần vuông,
  dọc dài). Chế độ **Vẽ vùng**: kéo để vẽ hình chữ nhật, chọn loại; chạm để đổi loại hoặc xoá.
  Chế độ **Sắp xếp cây**: kéo cây từ khay "Chưa đặt" lên sơ đồ, giữa các chỗ, vào kệ, hoặc về khay.
- **Kệ:** thêm kệ (1–6 tầng, mặc định 3), kéo kệ trên sơ đồ để đổi vùng; chạm vào kệ để xem mặt
  trước, giữ và kéo cây giữa các tầng, chèn trước cây khác, "+" để thêm từ khay, kéo xuống dưới để
  bỏ khỏi kệ. Giảm số tầng hoặc xoá kệ thì cây bị ảnh hưởng về khay; xoá không gian cũng vậy.
- **Hồ sơ cây:** vị trí hiện bằng tên, ví dụ "Kệ sắt, tầng 2 · Ban công · Mái che".

Chưa đo: độ mượt khi kéo thả với 50 cây trên máy thật.

## M3: nhật ký và nhắc bón phân theo chu kỳ

- **Hôm nay (S1, chưa có thời tiết):** cây đến hạn bón phân, gom theo chỗ đặt (vùng, phần còn lại
  của không gian, "Chưa đặt chỗ"); nhóm quá hạn lâu nhất lên trước. "Xong cả nhóm" tạo **một** bản
  ghi chứa danh sách ID cây; "Xong" từng cây cũng được. Có mục "Đã làm hôm nay".
- **Hoàn tác 5 giây** sau mỗi lần ghi (thông báo tự tắt, bản ghi được giữ).
- **Giữ lâu nút Xong:** chọn ngày (hôm nay, hôm qua, ngày khác trong 1 năm) để ghi bù, chọn hoặc
  tạo loại phân, thêm ghi chú. Lần sau mặc định dùng loại phân của lần bón gần nhất.
- **Chu kỳ:** mặc định 14 ngày, đổi được trong Cài đặt (lưu ở `users/{uid}.defaultFertilizeDays`,
  Cloud Functions đọc cùng trường khi dựng bản tin); đặt riêng cho cây (Hồ sơ cây) hoặc cho vùng (Không gian › Sửa
  vùng › chạm vùng). Ưu tiên: cây > vùng > mặc định. Cây chưa bón lần nào coi như đến hạn hôm nay.
- **Hồ sơ cây (S3):** hạn bón, nút ghi nhanh Tưới/Bón phân/Phun thuốc/Thay chậu/Ghi chú, nhật ký
  mới nhất trước, xoá ghi chép (bản ghi nhóm thì xoá cho cả nhóm, có hỏi lại).
- **Dấu quá hạn:** nhãn đỏ trên thẻ Bộ sưu tập, chấm đỏ trên chậu ở sơ đồ, "n quá hạn bón" trên kệ.
  Chỉ tính quá hạn từ 1 ngày; đến hạn hôm nay không đánh dấu.
- **Cài đặt:** quản lý loại phân (thêm, đổi tên, xoá). Bản dev có nút "Cây mẫu để thử".
- Quy tắc Firestore: loại việc phải hợp lệ; lịch 1–365 ngày, đích là cây hoặc vùng; loại phân phải
  có tên (12 test quy tắc).

Chưa làm/chưa đo: nhật ký đọc toàn bộ bản ghi (ổn với
vài trăm bản ghi/năm, cần phân trang khi lớn hơn); chưa thử ghi khi mất mạng trên Firebase thật.

## M4: bản tin và thời tiết

Phần máy chủ nằm ở `firebase/functions` (TypeScript, Cloud Functions thế hệ 2, vùng `asia-southeast1`):

- **`refreshWeather`** (mỗi 3 giờ): lấy dự báo Open-Meteo cho Huế (7 ngày qua + 7 ngày tới, theo giờ),
  đánh giá quy tắc, ghi `weather/hue` gồm chuỗi số liệu và lời khuyên; lưu số liệu ngày đã qua ở
  `weather/hue/days/{ngày}`. Lỗi mạng thì giữ dự báo cũ và ghi `lastError`.
- **`sendDigests`** (mỗi 15 phút): tìm người dùng có `digestMinuteOfDay` trong 15 phút vừa qua, chưa
  có bản tin hôm nay; dựng bản tin (việc thời tiết theo vùng + việc bón đến hạn), ghi
  `users/{uid}/digests/{ngày}` (có `ruleId`, `ruleVersion` từng việc), gửi FCM nếu có việc.
  Ngày không có việc thì ghi bản tin `sent: false` và **không gửi** (FR4.4). Dự báo cũ hơn 12 giờ thì
  vẫn gửi việc theo lịch và ghi rõ thiếu dữ liệu thời tiết (FR4.6).
- **Quy tắc dạng dữ liệu** (`src/rules/default_rules.ts`, phiên bản 2): ngưỡng và lời khuyên theo
  từng loại vùng, theo PRD bảng 8.5. Đặt tài liệu `rules/current` để chỉnh từ xa mà không cần triển
  khai lại. Bộ đánh giá (`src/rules/evaluate.ts`) là hàm thuần, có test.
- Bộ tính hạn bón có cả bản Dart (ứng dụng) và TypeScript (bản tin). Hai bản chạy cùng bộ dữ liệu mẫu
  `shared/fixtures/care_cases.json` trong test để không lệch nhau.

```bash
cd firebase/functions
npm ci
npm test                                  # 26 test
npm run backtest -- 2025-09-01 2026-12-05 # chạy lại quy tắc trên dữ liệu lịch sử Huế
```

Ứng dụng:

- **Hôm nay (S1) đầy đủ:** thẻ thời tiết 24 giờ tới (mưa, nhiệt độ cao nhất, độ ẩm thấp nhất, giờ cập
  nhật); "Theo thời tiết": mỗi quy tắc một thẻ có lý do, mỗi vùng một việc, "Xong" một chạm ghi một
  bản ghi `check` kèm `ruleId` cho mọi cây trong vùng; ghi chú "Hoãn bón phân: …" trong phần bón phân.
  Thiếu dữ liệu hoặc dự báo quá 12 giờ thì báo rõ, việc theo lịch vẫn hiện.
- Ứng dụng **không tự đánh giá quy tắc**: chỉ đọc lời khuyên trong `weather/{thành phố}` rồi ghép
  với vùng của người dùng.
- **Thông báo:** thẻ "Nhận bản tin lúc 17:00 · Bật" trên S1 (chưa hỏi quyền lúc thiết lập lần đầu);
  thiết bị lưu ở `users/{uid}/devices/{FID}`. Chạm thông báo mở tab Hôm nay.
- **Cài đặt (S7):** bốn nhóm Bản tin hằng ngày (thông báo, giờ, thành phố, xem trước việc hôm nay),
  Chăm sóc (loại phân, chu kỳ bón mặc định), Dữ liệu (tài khoản ẩn danh, đồng bộ, ảnh chờ tải lên),
  Về ứng dụng. Thông báo bị từ chối thì có thẻ hướng dẫn kèm nút mở Cài đặt điện thoại (kênh
  `kiengla/system` trong `AppDelegate.swift` và `MainActivity.kt`). Bản dev có trang Chẩn đoán riêng
  với "Cây mẫu", "Thời tiết mẫu" (mưa lớn, nắng nóng, giữa đợt mưa, bình thường, không có dữ liệu)
  và bản ghi thử đồng bộ.
- Lời khuyên có `remind: false` (giữa đợt, hôm nay không nhắc) chỉ hiện một dòng trên thẻ thời tiết,
  không tạo việc; vẫn dùng cho ghi chú bón phân. Bộ quy tắc v1 không có trường này thì coi như nhắc.

### Ngưỡng quy tắc v2 (12/12/2026, câu hỏi Q7 của PRD)

Chạy lại v1 trên dữ liệu Huế 01/09/2025 – 05/12/2026 thấy 261/461 ngày (57%) có lời khuyên, chuỗi dài
nhất 33 ngày liền; tháng 9–11 gần như ngày nào cũng "Mưa kéo dài", tháng 6/2026 có 25 ngày "Nắng
nóng, khô". v2 đổi:

| | v1 | v2 |
|---|---|---|
| Ngày mưa | từ 5 mm | từ 10 mm |
| Mưa kéo dài | nhắc mỗi ngày trong đợt | nhắc hôm trước đợt, rồi cứ 3 ngày một lần (ngày 3, 6, …) |
| Nắng nóng, khô | nhắc mỗi ngày | nhắc ngày đầu đợt, rồi cứ 3 ngày một lần |
| Vừa hết mưa dài | 2 ngày sau đợt | chỉ ngày khô đầu tiên |
| Mưa lớn (từ 30 mm/24 giờ) | mỗi ngày | không đổi |

Ngày không nhắc, lời khuyên vẫn hiện trên thẻ thời tiết và vẫn hoãn bón phân, nhưng không tạo việc và
không làm bản tin gửi đi. Số ngày nhắc là `thresholds.repeatEveryDays` (đổi được qua `rules/current`).

| | v1 | v2 |
|---|---|---|
| Ngày có lời khuyên (hiện trên thẻ) | 261 (57%) | 198 (43%) |
| Ngày có việc nhắc theo thời tiết | 261 (57%) | 96 (21%) |
| Chuỗi nhắc liền nhau dài nhất | 33 ngày | 7 ngày |
| Tháng nhắc nhiều nhất | 28/30 (09/2026) | 15/30 (11/2025) |

Báo cáo: `firebase/functions/backtest/hue-v2-2025-09-01-2026-12-05.md` (có cột "Sai?" để đánh dấu)
và tệp `.csv` cùng tên; bản v1 giữ lại để so. Giả định dự báo đúng như thực tế, nên đây là mức nhắc
**tối đa**.

Giới hạn đã biết: bộ đánh giá không lưu trạng thái, nên nếu dự báo hôm trước không thấy đợt mưa thì
lần nhắc đầu là ngày thứ 3 của đợt (mưa lớn vẫn nhắc ngay trong ngày).

### Việc M4 còn lại (cần tài khoản của bạn)

- [ ] `firebase deploy --only functions,firestore -P dev` (cần gói Blaze; Cloud Scheduler tính phí rất nhỏ).
- [ ] Bật Push Notifications cho iOS (xem mục M0) rồi thử nhận bản tin thật trên iPhone và Android.
- [ ] Quan sát 14 ngày liên tiếp: bản tin đến đúng giờ (trễ tối đa 15 phút) trên cả hai máy.

Chưa làm: chế độ mùa và lời khuyên trước/trong/sau đợt mưa đầy đủ (F7, F8: giai đoạn sau); bản tin
trên S1 dùng lời khuyên đánh giá lúc lấy dự báo (tối đa 3 giờ trước), có thể khác chút với bản tin 17:00.

## Quyết định thiết kế đáng chú ý

- `save()` không chờ máy chủ xác nhận: khi mất mạng, Future của Firestore chỉ xong
  lúc có mạng lại, nhưng bản ghi đã nằm trong bộ nhớ đệm và hiện ngay.
- ID tạo trên máy, nên ghi lại cùng bản ghi không sinh bản trùng.
- Ngày mua lưu dạng chuỗi `YYYY-MM-DD` để không lệch múi giờ.
- Vùng nằm trong tài liệu của không gian để giảm số lượt đọc (chi phí thấp).
- Một lần chạm "Xong" theo vùng = một bản ghi chứa danh sách ID cây.
- Kệ: mọi tầng thừa kế vùng tại vị trí kệ (kệ 2–3 tầng, không có đèn riêng).
- Vùng chồng nhau: vùng nhỏ nhất thắng.
