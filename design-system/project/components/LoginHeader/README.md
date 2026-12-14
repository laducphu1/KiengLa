# LoginHeader

Đầu màn Đăng nhập: lá của logo trên nền `brand-forest`, nối tiếp `SplashScreen` nên lúc vào màn này lá như chỉ dời lên.

Dựng từ `_BrandHeader` trong `lib/presentation/auth/login_page.dart`.

- **Đầy đủ** (lần đầu mở, chưa chọn cách đăng nhập): cao khoảng 55% màn hình (300–520px), lá 104px, "Kiểng lá" 28/36 đậm 600 `brand-cream`, rồi "Đăng nhập để giữ bộ sưu tập khi đổi máy hoặc cài lại ứng dụng." `body-medium` `on-brand-forest-variant`.
- **Thu gọn** (đã chọn email): cao 236px, lá 56px, tên 22/28, không có dòng phụ. Chuyển giữa hai cỡ trong 250 ms.
- **Bỏ qua:** nút chữ `brand-cream` ở góc phải trên, vào app bằng tài khoản ẩn danh. Có ở cả hai cỡ.
- Thanh trạng thái chữ sáng. Chỉ dùng ở lần đầu mở; mở từ Cài đặt thì không có đầu xanh này.
