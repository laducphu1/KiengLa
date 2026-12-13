# SpaceHeader

Phần đầu màn Không gian: tiêu đề kèm tóm tắt, chip chọn không gian, hai chế độ của sơ đồ.

Dựng tay từ `_SpacesView`, `_SpaceChips`, `_SpaceMenu` và `SegmentedButton` trong `lib/presentation/pages/spaces_page.dart`.

- **Tiêu đề:** "Không gian" 24px đậm 600, căn trái; dưới là `body-medium` `on-surface-variant` "Ban công · 9 cây · 1 kệ · 1 quá hạn bón" (bỏ vế kệ khi chưa có kệ, bỏ vế quá hạn khi không có cây quá hạn). Nút ba chấm bên phải: "Sửa tên, hình dạng", "Xoá không gian".
- **Chip không gian:** một chip cho mỗi không gian, chip đang xem nền `secondary-container` có dấu tích; chip cuối "+ Thêm" mở hộp thoại tạo không gian. Chạm một lần là đổi, không cần mở menu.
- **Hai chế độ:** nút chia đôi "Sắp xếp cây" (`open_with`) và "Vẽ vùng" (`crop_square`), bo `radius-full`.
- **Hướng dẫn:** một dòng `body-small` `on-surface-variant` đổi theo chế độ: "Giữ và kéo cây từ khay lên sơ đồ, hoặc thả vào kệ." / "Kéo trên sơ đồ để vẽ một vùng. Chạm vào vùng để đổi loại hoặc xoá."
