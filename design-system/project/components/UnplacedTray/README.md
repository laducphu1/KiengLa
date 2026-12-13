# UnplacedTray

Khay "Chưa đặt" ở đáy màn Không gian: nguồn để kéo cây lên sơ đồ, và nơi thả cây để bỏ vị trí.

Dựng tay từ `_Tray` trong `lib/presentation/pages/spaces_page.dart`.

- **Chỉ hiện ở chế độ Sắp xếp cây.** Nền `surface-container-low`, viền trên `outline-variant`; khi có cây kéo vào thì nền `primary-container`.
- **Đầu khay:** "Chưa đặt · 2 cây" `title-small`; bên phải nút chữ "Thêm kệ" (`shelves`).
- **Chậu:** `PotToken` 44px, tên dưới chậu `label-small` một dòng có "…", mỗi ô rộng 68px, cuộn ngang.
- **Trống:** "Mọi cây đều đã có chỗ." `body-small` `on-surface-variant`; khi đang kéo cây vào: "Thả vào đây để bỏ vị trí của cây."
