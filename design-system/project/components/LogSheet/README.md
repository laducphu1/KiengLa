# LogSheet

Bảng trượt ghi việc có tuỳ chọn, mở khi giữ lâu một nút ghi việc (Hồ sơ cây, "Xong" ở Hôm nay).

Dựng tay từ `showLogOptions` và `_LogOptionsSheet` trong `lib/presentation/care/care_widgets.dart`.

- **Khung:** như `ZoneSheet`: nền `surface-container-low`, bo trên `radius-28`, tay nắm.
- **Tiêu đề** 22/28 "Ghi bón phân" (theo loại việc); dưới là ghi cho ai, `body-medium` `on-surface-variant`: tên cây, hoặc "3 cây ở Ban công · Mái che".
- **Ngày làm** (`label-large` `on-surface-variant`): chip Hôm nay, Hôm qua, "Chọn ngày…".
- **Loại phân** (chỉ khi bón phân): "Không ghi", các loại đã có, "+ Loại mới". Chọn sẵn loại dùng lần trước.
- Ô ghi chú viền, "Ghi chú (không bắt buộc)"; với Ghi chú thì bắt buộc và mở sẵn bàn phím.
- **Nút** `primary` rộng hết: "Ghi", hoặc "Ghi bù ngày 12/12/2026" khi chọn ngày khác hôm nay.
