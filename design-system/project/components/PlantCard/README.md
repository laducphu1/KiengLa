# PlantCard

Thẻ một cây trong lưới Bộ sưu tập: ảnh vuông, tên giống, tháng mua và thời gian đã nuôi, chỗ đặt.

Dựng tay từ `PlantCard` trong `lib/presentation/pages/collection_page.dart`.

- **Dùng khi:** lưới 2 cột, khe `space-12`, rộng tối đa 220px mỗi thẻ, xếp theo tên A–Z.
- **Chữ:** tên `title-small` một dòng có "…"; dòng phụ `body-small` `on-surface-variant` "Mua 03/2026 · 9 tháng" (cây mua trong tháng này: "mới mua"), luôn một dòng.
- **Chỗ đặt:** `label-small` `on-surface-variant` với chấm màu vùng 8px: "Ban công · Mái che", "Kệ sắt · tầng 2", "Chưa đặt chỗ" (không chấm). Không hiện với cây không còn nuôi.
- **Quá hạn:** `OverdueBadge` dạng nhãn ở góc trên trái ảnh: "Quá hạn 5 ngày".
- **Không còn nuôi:** ảnh xám, mờ 55%; nhãn `inverse-surface` "Đã chết" hoặc "Đã bán, tặng" ở góc trên trái.
- **Cần truyền:** cây (tên, ngày mua, trạng thái, ảnh), số ngày quá hạn, chỗ đặt ngắn và loại vùng.
- **Không:** thêm nút lên thẻ; chạm cả thẻ để mở hồ sơ cây.
