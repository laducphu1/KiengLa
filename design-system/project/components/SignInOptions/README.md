# SignInOptions

Hai lựa chọn đăng nhập trên tấm nền `surface` bo trên `radius-28`, gối lên `LoginHeader` 28px.

Dựng từ `_options` trong `lib/presentation/auth/login_page.dart`.

- "Tiếp tục với Google" nút tonal cao 52px, chữ "G" đậm thay cho logo Google (không dùng logo có bản quyền). "Tiếp tục với email" nút viền (`mail`), cao 52px. Hai nút cách nhau `space-12`.
- Dưới cùng là `body-small` `on-surface-variant`: lần đầu mở "Bỏ qua thì dữ liệu chỉ gắn với máy này. Có thể đăng nhập sau trong Cài đặt."; mở từ Cài đặt "Đăng nhập vào tài khoản đã có từ trước thì dữ liệu trên máy này không gộp vào tài khoản đó."
- Chỉ hai lựa chọn: ô email chưa hiện cho tới khi chọn email (`EmailAuthForm`).
- Nền trang phía sau tấm này là `surface`, nên khi bàn phím mở không lộ màu xanh; `brand-forest` chỉ nằm sau hai góc bo.
