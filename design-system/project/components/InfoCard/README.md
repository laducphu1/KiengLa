# InfoCard

Thẻ báo tin ngay trong màn, thay cho thanh thông báo khi tin cần ở lại: biểu tượng `primary`, một dòng tiêu đề và một dòng giải thích.

Dựng từ `_InfoCard` trong `lib/presentation/auth/login_page.dart`.

- Nền `surface-container-high`, bo `radius-12`, đệm `space-16`; tiêu đề 14/20 đậm 500, thân `body-medium` `on-surface-variant`.
- Dùng ở hai chỗ: "Đã gửi thư đặt lại mật khẩu" (`mark_email_read`, "Tới ban@gmail.com. Mở thư, đặt mật khẩu mới rồi đăng nhập lại ở đây.") và đầu trang "Giữ dữ liệu bằng tài khoản" khi mở từ Cài đặt (`cloud_done`, "Cây và nhật ký trên máy này được giữ nguyên").
- Được đọc lên ngay khi hiện (vùng thông báo trực tiếp cho trình đọc màn hình).
- Không dùng màu `error` hay `tertiary` cho thẻ này: đây là tin trung tính.
