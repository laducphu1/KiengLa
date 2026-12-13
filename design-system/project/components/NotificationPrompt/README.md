# NotificationPrompt

Thẻ viền mời bật thông báo, hiện một lần trên đầu Hôm nay cho đến khi người dùng bật hoặc từ chối.

Dựng tay từ `NotificationPrompt` trong `lib/presentation/pages/today_weather.dart`.

- Thẻ viền `outline-variant`, không nền; biểu tượng chuông `on-surface-variant`.
- Tiêu đề `title-small` "Nhận bản tin lúc 17:00" (giờ theo Cài đặt), dòng phụ `body-small`: "Tối đa một thông báo mỗi ngày, chỉ khi có việc."
- Nút filled "Bật" mở hộp thoại quyền của hệ điều hành.
- **Không:** hỏi quyền ngay lúc thiết lập lần đầu; không hiện lại sau khi đã từ chối.
