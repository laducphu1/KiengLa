# SubmitHint

Dòng nói vì sao nút chính đang khoá, đặt ngay dưới nút: theo quy tắc "nút bị khoá thì nói còn thiếu gì, không chỉ làm mờ".

Dựng từ `_blockedReason` trong `lib/presentation/auth/login_page.dart`.

- `body-small` `on-surface-variant`, căn giữa, cách nút `space-8`.
- Câu theo thứ tự thiếu: "Nhập email để đăng nhập." → "Nhập mật khẩu để đăng nhập." → (Tạo tài khoản) "Nhập thêm 2 ký tự mật khẩu để tạo tài khoản."
- Ở chế độ Tạo tài khoản, dưới ô Mật khẩu có dòng hỗ trợ đếm ngược: "Ít nhất 6 ký tự · còn thiếu 2", đủ thì "Ít nhất 6 ký tự".
- Nút đủ điều kiện thì dòng này biến mất.
