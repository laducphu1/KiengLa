# PotToken

Chậu tròn 44px đặt trên sơ đồ không gian; kéo được để đổi chỗ.

Dựng tay từ `PotToken` và `DraggablePot` trong `lib/presentation/spaces/space_map.dart`.

- **Hình:** ảnh cây cắt tròn (`radius-full`), viền trắng 2px, bóng `shadow-pot`.
- **Quá hạn:** chấm `OverdueBadge` ở góc trên phải, lệch ra ngoài 2px, cỡ 32% chậu.
- **Đang kéo:** chậu phóng 1.15 lần, nằm giữa ngón tay; chỗ cũ mờ 30%.
- **Khi vẽ vùng:** chậu mờ 35% và không nhận chạm, chỉ để biết đang vẽ quanh cây nào.
- **Cần truyền:** ảnh cây, cờ quá hạn. Toạ độ do sơ đồ quyết định (điểm chuẩn hoá 0–1).
- **Không:** ghi chữ lên chậu; tên hiện khi chạm, và dưới chậu trong khay "Chưa đặt".
