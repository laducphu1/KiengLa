# EmailAuthForm

Bước email của màn Đăng nhập: một nút chuyển "Đăng nhập | Tạo tài khoản", hai ô nhập và MỘT nút chính có chữ theo chế độ.

Dựng từ `_emailStep` trong `lib/presentation/auth/login_page.dart`.

- **Nút chuyển:** `SegmentedButton` của Material 3 (`.kl-seg`), mục đang chọn có dấu tích. Lần đầu mở mặc định Đăng nhập; mở từ Cài đặt mặc định Tạo tài khoản.
- **Ô nhập:** Email và Mật khẩu viền ngoài, mật khẩu có nút hiện/ẩn (`visibility`). Tắt tự sửa chính tả và gợi ý chữ.
- **Lỗi:** hiện ngay dưới ô liên quan (`.kl-field--error`, chữ `error` 12/16), không ở thanh thông báo. Lỗi về email (không hợp lệ, đã có tài khoản, chưa nhập khi bấm Quên mật khẩu) dưới ô Email; các lỗi khác ("Email hoặc mật khẩu không đúng.") dưới ô Mật khẩu. Gõ lại thì lỗi biến mất.
- **Nút chính** filled cao 52px: "Đăng nhập" hoặc "Tạo tài khoản". Khi đang gửi, chữ thay bằng vòng xoay nhỏ. Bị khoá thì có `SubmitHint` bên dưới.
- "Quên mật khẩu?" nút chữ, chỉ ở chế độ Đăng nhập. Gửi xong hiện `InfoCard` "Đã gửi thư đặt lại mật khẩu".
- Cuối cùng "Cách khác: Google" (`arrow_back`) quay về `SignInOptions`.
