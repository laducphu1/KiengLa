# DoneButton

Nút xác nhận một chạm cho việc chăm sóc; giữ lâu để chọn loại phân, ngày hoặc ghi chú.

Dựng tay từ `DoneButton` trong `lib/presentation/care/care_widgets.dart`.

- **Tonal** (`secondary-container` / `on-secondary-container`), chữ "Xong": việc của một cây và việc thời tiết của một vùng.
- **Filled** (`primary` / `on-primary`), chữ "Xong cả nhóm": chỉ khi nhóm có từ 2 cây.
- Cao 40px, bo `radius-full`, chữ `label-large`.
- **Cần truyền:** hành động chạm, hành động giữ lâu. Sau khi chạm luôn hiện `UndoSnackBar`.
- **Không:** hỏi xác nhận trước khi ghi; hoàn tác thay cho hỏi.
