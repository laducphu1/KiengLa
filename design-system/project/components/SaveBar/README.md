# SaveBar

Dòng mã ID và thanh Lưu ở cuối màn Thêm cây / Sửa cây.

Dựng tay từ `_CodeLine` và `_SaveBar` trong `lib/presentation/plant_form/plant_form_page.dart`.

- **Dòng mã** (`sell`, `body-medium` `on-surface-variant`): khi thêm, "Mã sẽ là **KL-0013** · ghi lên thẻ chậu để dễ tìm", mã đậm `on-surface`; khi sửa, "Mã KL-0007 · không đổi khi sửa".
- **Thanh Lưu:** ghim dưới cùng, nền `surface`, kẻ trên `outline-variant`. Nút `primary` rộng hết, cao 52px: "Lưu cây" khi thêm, "Lưu thay đổi" khi sửa, "Đang lưu…" khi đang lưu.
- **Còn thiếu:** nút bị khoá và nói thiếu gì, `body-small` ở trên nút: "Cần ảnh và tên dòng để lưu", "Cần ảnh để lưu" hoặc "Cần tên dòng để lưu".
