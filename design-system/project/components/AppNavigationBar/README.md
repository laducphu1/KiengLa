# AppNavigationBar

Thanh điều hướng dưới với năm tab: Hôm nay, Bộ sưu tập, Thêm cây, Không gian, Cài đặt.

Dựng tay từ `AppShell` trong `lib/presentation/shell/app_shell.dart`.

- Nền `surface-container`, cao 80px; mục đang chọn có chỉ báo 64×32 `secondary-container` bo `radius-16`.
- Nhãn `label-medium`; biểu tượng outlined: `wb_sunny`, `grid_view`, `add_circle`, `map`, `settings`.
- Ứng dụng luôn mở vào Hôm nay; chạm thông báo bản tin cũng về Hôm nay.
