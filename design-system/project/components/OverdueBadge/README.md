# OverdueBadge

Dấu quá hạn bón phân: nhãn chữ trên thẻ cây, hoặc chấm tròn trên chậu và kệ ở sơ đồ.

Dựng tay từ `OverdueDot` trong `lib/presentation/care/care_widgets.dart` và nhãn trong `PlantCard`.

- **Nhãn:** nền `error`, chữ `on-error` kiểu `label-small`, bo `radius-8`, đệm 2px × `space-6`. Luôn có số ngày: "Quá hạn 5 ngày" (ngắn, vì nằm trên ảnh thẻ cây rộng khoảng 170px).
- **Chấm:** tròn `radius-full`, nền `error`, viền trắng 2px; 14px mặc định, bằng 32% cỡ chậu khi gắn trên chậu.
- **Chỉ dùng cho quá hạn.** Đến hạn hôm nay không có dấu; trạng thái đó chỉ nằm trong danh sách Hôm nay.
- Chấm chỉ mang nghĩa bằng màu, nên luôn có chữ "Quá hạn …" ở nơi người dùng mở ra (hồ sơ cây, Hôm nay).
