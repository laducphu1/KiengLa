# WeatherRuleCard

Mục "Theo thời tiết": mỗi quy tắc một thẻ, mỗi chỗ có cây một dòng, xác nhận bằng một chạm.

Dựng tay từ `WeatherTasksSection` và `_WeatherTaskTile` trong `lib/presentation/pages/today_weather.dart`.

- **Tiêu đề mục:** `title-medium` "Theo thời tiết", bên phải "1/2 chỗ xong" `body-small` `on-surface-variant`.
- **Mỗi dòng:** chấm màu vùng 10px (`zone-*`) + "Ban công · Hứng mưa · 1 cây" `label-medium`; lời khuyên `body-large`, xuống dòng, không cắt; nút tonal "Xong" bên phải.
- **Đã xong hôm nay:** lời khuyên chuyển `on-surface-variant`, nút thay bằng dấu `check` + "Đã xong" màu `primary`.
- Các dòng cách nhau bằng đường kẻ `outline-variant` thụt `space-16`.
- Tên và lý do quy tắc đã nằm ở `WeatherCard`; chỉ khi có từ hai quy tắc, mỗi thẻ mới ghi "Tên · lý do" ở đầu (`label-medium`).
