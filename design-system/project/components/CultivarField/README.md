# CultivarField

Ô "Tên dòng" có gợi ý các tên đã dùng.

Dựng tay từ `_CultivarField` và `_Suggestions` trong `lib/presentation/plant_form/plant_form_page.dart`; gợi ý từ `suggestCultivarNames` trong `lib/domain/logic/text.dart`.

- **Ô nhập:** viền, nhãn "Tên dòng", dòng phụ "Theo cách người bán gọi". Tắt tự sửa chính tả và gợi ý chữ (tên Latin hay bị bàn phím đổi sai).
- **Gợi ý:** tối đa 5 tên; tên bắt đầu bằng chữ đã gõ đứng trước, không phân biệt dấu. Bảng nổi nền `surface-container`, bo `radius-8`, độ nổi 2. Mỗi dòng: tên `body-large`, dưới là số cây `body-small` `on-surface-variant`: "Đang có 2 cây", hoặc "Không còn nuôi · 1 cây". Nhờ vậy biết ngay mình đã có dòng này chưa.
