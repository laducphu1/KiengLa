# SpaceMap

Sơ đồ 2D của một không gian: vùng điều kiện, kệ, chậu cây.

Dựng tay từ `SpaceMap` trong `lib/presentation/spaces/space_map.dart` và dòng báo kệ trong `lib/presentation/pages/spaces_page.dart`.

- **Khung:** theo tỷ lệ hình dạng không gian (ngang dài 2:1, gần vuông 4:3, dọc dài 3:4), rộng hết lề trang; bo `radius-12`, viền `outline`. Nền là màu loại của phần còn lại ở 12% trên `surface`; góc dưới phải ghi "Còn lại: Hứng mưa" `label-small` `on-surface-variant`.
- **Vùng:** chữ nhật tô màu vùng 35% trên `surface`, viền màu vùng 1.5px, tên vùng `label-small` đậm 600 ở góc trên trái. Vùng nhỏ nằm trong vùng lớn thì vùng nhỏ thắng.
- **Kệ:** hộp 96×58 nền `surface`, viền `outline`, bo `radius-8`, `shadow-card`: tên kệ, "3 tầng · 4 cây", và "1 quá hạn bón" màu `error` khi có. Chạm mở trang kệ; kéo để dời kệ.
- **Đang kéo cây qua kệ:** kệ viền `primary` 2.5px vẽ ra ngoài (chữ không xuống dòng), và hiện dòng `inverse-surface` "Thả để đặt lên tầng trên cùng của Kệ sắt" phía trên khay. Thả xong có SnackBar nhắc chạm kệ để đổi tầng.
- **Chế độ Vẽ vùng:** kéo để vẽ khung nét đứt `primary` nền 15%, thả ra thì mở `ZoneSheet`. Kệ và chậu mờ 35%, không nhận chạm.
