# SplashScreen

Màn khởi động: lá của logo ở đúng giữa nền `brand-forest`, nối liền từ app icon khi mở app. Chờ quá 1 giây mới hiện tên app và tiến trình.

Có hai lớp. Splash tĩnh do iOS/Android vẽ trước khi Flutter chạy (`flutter_native_splash`, ảnh trong `app/assets/splash/`). Sau đó `SplashLoading` trong `lib/presentation/session/splash_loading.dart` thay cho vòng xoay lúc chờ đăng nhập và tải cài đặt.

- **Lá:** ảnh `assets/Logo/leaf.png` cỡ 144pt, đặt đúng tâm màn hình ở cả hai lớp, nên khi Flutter vẽ khung đầu tiên không có gì xê dịch. Android 12+ dùng ảnh 960px riêng để lá to tương đương trong khung icon tròn của hệ thống.
- **Chờ lâu (sau 1 giây, hiện dần 300 ms):** "Kiểng lá" `headline-small` đậm 600 màu `brand-cream`, đỉnh chữ cách tâm 98px; dưới đáy cách 88px là thanh tiến trình 120 × 4px (nền `brand-cream` 20%, vạch `inverse-primary`) và "Đang mở vườn của bạn…" `body-medium` màu `on-brand-forest-variant`. Mở nhanh dưới 1 giây thì không hiện, tránh nháy chữ.
- **Thanh trạng thái:** chữ sáng trên splash (`UIStatusBarStyleLightContent` lúc khởi động, `SystemUiOverlayStyle.light` trong Flutter); các màn sau tự đặt lại.
- Không thêm khẩu hiệu, ảnh minh hoạ hay nút trên màn này.
