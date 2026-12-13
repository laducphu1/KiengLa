# TaskGroupCard

Mục "Bón phân" trên Hôm nay: tiêu đề mục, rồi mỗi chỗ đặt một thẻ, trong thẻ là từng cây đến hạn.

Dựng tay từ `_SectionHeader`, `_GroupCard`, `_TaskTile` trong `lib/presentation/pages/today_page.dart`.

- **Tiêu đề mục:** `title-medium` "Bón phân", bên phải "4 cây đến hạn · NPK 20-20-20" (chưa có loại phân thì "chưa chọn loại phân").
- **Đầu thẻ:** chấm màu vùng (nếu chỗ đó có loại vùng), tên chỗ `title-small`, số cây `body-small`; nút filled "Xong cả nhóm" khi có từ 2 cây.
- **Mỗi cây:** ảnh 48px bo `radius-8`, tên `body-large` một dòng, dòng phụ "mã · hạn" `body-medium` (`error` khi quá hạn, còn lại `on-surface-variant`), nút tonal "Xong". Chạm cả dòng mở hồ sơ cây.
- **Thứ tự:** nhóm có cây quá hạn lâu nhất lên trước; "Chưa đặt chỗ" cuối, không có chấm.
- Dưới các nhóm có một dòng gợi ý `body-small` căn giữa: "Giữ nút Xong để đổi loại phân hoặc ghi bù ngày trước."
