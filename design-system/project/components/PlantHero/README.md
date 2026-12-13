# PlantHero

Phần đầu màn Hồ sơ cây: ảnh lớn có nút nổi, tên dòng, dòng phụ và nút chỗ đặt.

Dựng tay từ `SliverAppBar` và `_Title` trong `lib/presentation/plant_detail/plant_detail_page.dart`.

- **Ảnh:** cao 320px, tràn cả bề ngang và lên dưới thanh trạng thái. Chưa có ảnh thì `surface-container-highest` với `eco` màu `outline`. Cây không còn nuôi: ảnh xám, mờ 55%.
- **Nút nổi:** quay lại (`arrow_back`), sửa hồ sơ (`edit`), thêm thao tác (`more_horiz`): tròn 44px, nền `surface` 85% để đọc được trên mọi ảnh. Cuộn qua ảnh thì thanh ghim lại, nền `surface`, hiện tên dòng.
- **Tên dòng:** 24/32 đậm 600, chọn và chép được. Dòng phụ `body-medium` `on-surface-variant`: "KL-007 · Mua 01/2026 · nuôi 11 tháng". Cây không còn nuôi bỏ vế "nuôi …" vì chưa lưu ngày chết hoặc bán.
- **Nút chỗ đặt** (chỉ khi đang nuôi): viền `outline-variant`, bo `radius-8`, cao 36px; chấm màu vùng, tên chỗ, mũi tên. Chạm để sang Không gian. Chưa đặt: biểu tượng `map`, chữ `primary` "Chưa đặt chỗ · đặt trong Không gian".
- Thao tác trong menu ba chấm: "Đánh dấu đang nuôi" (khi không còn nuôi), "Đánh dấu đã chết", "Đánh dấu đã bán/tặng", "Xoá hồ sơ cây".
