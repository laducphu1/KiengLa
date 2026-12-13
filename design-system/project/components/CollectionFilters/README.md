# CollectionFilters

Phần đầu màn Bộ sưu tập: tiêu đề kèm tóm tắt, ô tìm kiếm, hàng chip lọc có số đếm.

Dựng tay từ `_CollectionView`, `_SearchBox`, `_FilterChips` trong `lib/presentation/pages/collection_page.dart`.

- **Tiêu đề:** "Bộ sưu tập" 24px đậm 600, căn trái; dưới là `body-medium` `on-surface-variant` "12 cây đang nuôi · 2 quá hạn bón" (không có cây quá hạn thì bỏ vế sau; mục Không còn nuôi: "3 cây không còn nuôi").
- **Ô tìm:** cao 52px, bo `radius-full`, nền `surface-container-high`, biểu tượng `search`; gợi ý "Tìm tên dòng, mã ID, người bán"; có chữ thì hiện nút `close` để xoá. Tắt tự sửa chính tả và gợi ý chữ: iOS từng đổi "philo" thành "phill".
- **Chip:** Đang nuôi, mỗi không gian, Chưa đặt, Không còn nuôi, Tất cả; mỗi chip kèm số cây (không tính ô tìm). Chip đang chọn nền `secondary-container` có dấu tích, chip khác viền `outline-variant`. Hàng cuộn ngang và tự cuộn tới chip vừa được chọn.
- **Khi đang tìm:** dòng `body-small` "2 cây khớp “philo”" ngay trên lưới; không có kết quả thì "Không tìm thấy cây khớp “…”." ở giữa.
