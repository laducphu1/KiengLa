Kiểng lá là ứng dụng sổ tay chăm cây cho một người sưu tầm kiểng lá ở Huế: biết hôm nay cần làm gì với cây nào, theo lịch bón phân và theo thời tiết. Ứng dụng viết bằng Flutter, dùng Material 3 với một màu gốc xanh lá. Mọi màn phục vụ một khoảnh khắc chính: khoảng 17:00, mở máy, làm xong việc trong vài phút.

## Nội dung và giọng văn

- Viết tiếng Việt có dấu, câu ngắn, nói thẳng việc cần làm: "Kiểm tra lỗ thoát, bỏ nước đĩa lót", "Hoãn bón phân: dự báo mưa 48 mm trong 24 giờ tới".
- Không xưng hô. Không viết "bạn nên…", không "Hãy…". Nút là động từ ngắn: "Xong", "Xong cả nhóm", "Bật", "Lưu", "Hoàn tác".
- Viết hoa đầu câu, không viết hoa từng chữ. Tên giống cây giữ nguyên cách viết của người dùng ("Philodendron Pink Princess").
- Ngăn các phần bằng dấu chấm giữa có khoảng trắng: "Ban công · Mái che · 2 cây", "KL-007 · Quá hạn 5 ngày".
- Ngày `dd/mm` hoặc `dd/mm/yyyy`, tháng `mm/yyyy`, giờ `HH:mm` (24 giờ). Đơn vị có khoảng trắng: "48 mm", "37°C", "90%".
- Mỗi lời khuyên thời tiết có lý do kèm số đo cụ thể. Không nói "trời xấu" mà nói "Mưa 6 ngày liên tiếp, 10/12 đến 15/12".
- Nói rõ khi thiếu dữ liệu, không im lặng: "Chưa có dữ liệu thời tiết. Việc theo lịch vẫn hiện bình thường bên dưới."
- Không emoji, không dấu chấm than.

## Màu

- Mọi màu sinh ra từ `seed` (#2e7d32) theo Material 3. Không thêm màu thương hiệu thứ hai; khi cần nhấn mạnh, dùng vai trò có sẵn.
- Nền trang `surface`; thẻ `surface-container-low`; thanh điều hướng `surface-container`; hộp thoại `surface-container-high`; bảng trượt `surface-container-low`.
- Chữ chính `on-surface`, chữ phụ `on-surface-variant`, cả hai trên `surface` và mọi `surface-container-*`.
- Hành động chính của một thẻ: nút `primary`. Hành động lặp lại trên từng dòng: nút tonal `secondary-container`.
- `error` chỉ nghĩa là quá hạn bón phân (nhãn, chấm, dòng phụ đỏ). Không dùng `error` cho trang trí hay cảnh báo thời tiết.
- Thời tiết dùng họ `tertiary`, và chỉ tô màu khi thời tiết đòi việc: thẻ thời tiết nền `tertiary-container` khi có lời khuyên được nhắc; giữa đợt hoặc bình thường thì `surface-container-high`. Ghi chú hoãn bón nền `surface-container-high`, biểu tượng ô dù `tertiary`.
- Màu vùng `zone-covered`, `zone-rain-exposed`, `zone-indoor` dùng trên sơ đồ, chú giải, và làm chấm 10px trước tên chỗ trên Hôm nay. Trên sơ đồ: tô vùng ở 35% trên `surface`, nền không gian ở 12%, ô chú giải 50% kèm viền đậm. `zone-rain-exposed` và `zone-indoor` dưới 3:1 trên `surface` sáng, nên luôn đi kèm tên vùng.
- Màu thương hiệu `brand-forest`, `brand-leaf`, `brand-cream` và `on-brand-forest-variant` chỉ dùng cho logo, app icon, màn khởi động và đầu màn Đăng nhập lần đầu (`AppIcon`, `SplashScreen`, `LoginHeader`). Không đưa chúng vào các màn bên trong: ở đó mọi màu vẫn sinh từ `seed`.
- Ứng dụng hiện chỉ bật chủ đề Sáng. Giá trị chủ đề Tối là những gì Material 3 sinh từ cùng màu gốc, để dùng khi bật chế độ tối.

## Chữ

- Dùng phông hệ thống (SF Pro trên iOS, Roboto trên Android) qua `--font-system`; ứng dụng không kèm phông riêng.
- Tiêu đề mục trên Hôm nay: `title-medium`. Tên cây, tên nhóm, tên quy tắc: `title-small`. Dòng chính của danh sách: `body-large`; dòng phụ `body-medium`.
- Lý do, ngày mua, gợi ý: `body-small` màu `on-surface-variant`. Nhãn quá hạn, chú giải, giờ cập nhật: `label-small`. Chữ trên nút: `label-large`.
- Tên cây một dòng, cắt bằng "…". Lời khuyên thời tiết được xuống dòng, không cắt.

## Khoảng cách, bo góc, độ nổi

- Lề trang hai bên và đệm trong thẻ là `space-16`. Thẻ cách nhau `space-8`; khe lưới bộ sưu tập `space-12`. Hộp thoại đệm `space-24`.
- Thẻ bo `radius-12`, ảnh thu nhỏ và nhãn bo `radius-8`, hộp thoại và bảng trượt `radius-28`, nút và chậu `radius-full`.
- Thẻ nổi bằng `shadow-card`. Chậu trên sơ đồ có viền trắng 2px và `shadow-pot`. Không dùng bóng ở chỗ khác.

## Bố cục và hành vi

- Mở app: `SplashScreen` (lá trên nền `brand-forest`), rồi màn Đăng nhập lần đầu, sau đó vào thẳng Hôm nay.
- Ứng dụng mở vào Hôm nay. Năm tab dưới: Hôm nay, Bộ sưu tập, Thêm cây, Không gian, Cài đặt (`AppNavigationBar`).
- Hôm nay, từ trên xuống: `TodayHeader` (ngày giờ, tiêu đề, đếm việc và tiến độ), lời mời bật thông báo (`NotificationPrompt`, một lần), `WeatherCard`, "Theo thời tiết" (`WeatherRuleCard`), "Bón phân" (`FertilizeNote` rồi `TaskGroupCard`), "Đã làm hôm nay". Không còn việc nào thì `AllDoneCard` thay cho phần bón phân.
- Tiêu đề mục là `title-medium` bên trái, số đếm `body-small` `on-surface-variant` bên phải ("1/2 chỗ xong", "3 cây đến hạn · NPK 20-20-20").
- Ghi việc là một chạm (`DoneButton`, nút trên `FertilizeCard` và `QuickLog`), không hỏi xác nhận; luôn có `UndoSnackBar` 5 giây. Giữ lâu để mở `LogSheet` chọn loại phân, ngày hoặc ghi chú. Xoá ghi chép trong nhật ký thì giữ lâu và có hỏi xác nhận.
- Việc gom theo chỗ đặt (vùng trên sơ đồ hoặc tầng kệ), không theo loài.
- Bộ sưu tập, từ trên xuống: `CollectionFilters` (tiêu đề và tóm tắt, ô tìm, chip lọc có số đếm), lưới `PlantCard` 2 cột xếp tên A–Z, rồi `SearchAllCard` khi đang tìm. Cây không còn nuôi vẫn giữ để xem lại nhật ký, chỉ hiện khi chọn "Không còn nuôi" hoặc "Tất cả".
- Không gian, từ trên xuống: `SpaceHeader` (tiêu đề và tóm tắt, chip chọn không gian kèm "+ Thêm", hai chế độ Sắp xếp cây / Vẽ vùng, một dòng hướng dẫn), `SpaceMap`, `ZoneLegend` có số cây, rồi `UnplacedTray` (chỉ ở chế độ Sắp xếp cây). Chạm một vùng trên sơ đồ hoặc một mục chú giải để mở `ZoneSheet`.
- Khi vẽ vùng, cây và kệ vẫn hiện mờ 35% để biết đang vẽ quanh cây nào. Khi kéo cây qua kệ, báo trước cây sẽ nằm ở đâu ("Thả để đặt lên tầng trên cùng của Kệ sắt"), không chỉ báo sau khi thả.
- Hồ sơ cây, từ trên xuống: `PlantHero` (ảnh 320px có nút nổi, tên, dòng phụ, nút chỗ đặt), `FertilizeCard`, `QuickLog`, `CareJournal`, `PlantInfo`. Cây không còn nuôi: `PlantStatusCard` thay cho bón phân và ghi việc. Hành động hằng ngày ở trên, thông tin mua bán ở cuối.
- Thêm cây, từ trên xuống: `PhotoField`, `CultivarField`, `ChoiceChips` ngày mua, `ChoiceChips` đặt ở đâu (chỉ khi thêm), dòng mã và "Thêm chi tiết" (người bán, giá, tên khoa học, ghi chú), rồi `SaveBar` ghim dưới. Lưu xong hiện `SavedSheet`. Màn mở toàn màn hình với nút đóng (X), không phải quay lại.
- Đăng nhập, lần đầu mở: `LoginHeader` (lá trên `brand-forest`, "Bỏ qua"), rồi `SignInOptions` chỉ có Google và email. Chọn email thì đầu thu gọn và hiện `EmailAuthForm` (nút chuyển Đăng nhập / Tạo tài khoản, một nút chính). Mở từ Cài đặt khi đang không tài khoản: trang thường "Giữ dữ liệu bằng tài khoản" có nút quay lại, `InfoCard` giữ dữ liệu ở đầu, không có đầu xanh và "Bỏ qua".
- Nút bị khoá thì nói còn thiếu gì, không chỉ làm mờ (`SubmitHint`).
- Lỗi của ô nhập hiện ngay dưới ô đó, không ở thanh thông báo. Tin cần ở lại để đọc (đã gửi thư, dữ liệu được giữ) dùng `InfoCard`; thanh thông báo chỉ cho tin thoáng qua có Hoàn tác.
- Mọi ô nhập tên cây hoặc tìm kiếm tắt tự sửa chính tả và gợi ý chữ: tên Latin của kiểng lá hay bị bàn phím sửa sai.
- Ngày không có việc thì không có bản tin; màn Hôm nay khen "Xong việc hôm nay" (hoặc "Hôm nay không có việc") kèm lần bón tới.

## Biểu tượng

- Dùng bộ Material Icons của Flutter, kiểu outlined, 24px (16px trong hàng số đo thời tiết). Trong bản xem trước, tải phông "Material Icons Outlined" từ Google Fonts.
- Biểu tượng đang dùng: `wb_sunny` (Hôm nay, nắng nóng), `grid_view` (Bộ sưu tập), `add_circle_outline` (Thêm cây), `map` (Không gian), `settings` (Cài đặt), `eco` (ảnh cây trống, xong việc), `thunderstorm` (mưa), `wb_cloudy` (bình thường), `cloud_off` (thiếu dữ liệu), `umbrella` (hoãn bón), `notifications_none` (bản tin), `check` (đã xong), `search` (kiểm tra), `open_with` (Sắp xếp cây), `crop_square` (Vẽ vùng), `shelves` (Thêm kệ), `water_drop` (ghi bón cả vùng), `calendar_today` (chu kỳ bón), `delete` (xoá), `chevron_right` (mở tiếp), `arrow_back` (quay lại), `edit` (sửa hồ sơ), `more_horiz` (thêm thao tác), `tune` (đổi chu kỳ), `bug_report` (phun thuốc), `yard` (thay chậu), `edit_note` (ghi chú), `restore` (đánh dấu đang nuôi), `add` (loại phân mới, thêm cây khác), `photo_camera` (chụp ảnh, đổi ảnh), `photo_library` (thư viện), `sell` (mã ID), `mail` (đăng nhập bằng email), `visibility` (hiện mật khẩu), `mark_email_read` (đã gửi thư), `cloud_done` (dữ liệu được giữ). Tưới cũng dùng `water_drop`.
- Logo là hình lá (nhóm tài sản Logo); tên "Kiểng lá" vẫn đặt bằng chữ thường của hệ thống, không ghép chữ vào logo.

## Ảnh cây

- Ảnh do người dùng chụp, cao 320px tràn ngang ở đầu Hồ sơ cây, cắt vuông trên thẻ, tròn trên sơ đồ, vuông 48px bo `radius-8` trong danh sách việc. Cây không còn nuôi: ảnh xám, mờ 55%.
- Chưa có ảnh: ô `surface-container-highest` với biểu tượng `eco` màu `outline`, không dùng ảnh minh hoạ.

## Logo và màn khởi động

- Logo là lá tim kiểu Philodendron, nửa đốm kem kiểu "half moon", nghiêng nhẹ: đúng gu người sưu tầm kiểng lá đốm. Ảnh gốc trong nhóm tài sản Logo, vẽ bằng `app/tool/make_app_icon.py`; không vẽ lại bằng tay.
- `AppIcon`: lá trên nền `brand-forest`, bo góc do hệ thống. Android có icon adaptive (nền và lá tách lớp) và bản một màu.
- `SplashScreen`: cùng lá, cùng nền, ở đúng giữa màn hình, nên lúc bấm mở icon như phóng to thành splash. Chờ quá 1 giây mới hiện tên app và tiến trình.
