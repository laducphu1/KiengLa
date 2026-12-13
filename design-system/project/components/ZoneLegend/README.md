# ZoneLegend

Chú giải ba loại vùng dưới sơ đồ, kèm số cây của mỗi loại. Mỗi mục là một nút.

Dựng tay từ `_ZoneSummary` trong `lib/presentation/pages/spaces_page.dart`.

- **Hình:** ba nút viền `outline-variant`, chia đều một hàng, cao 48px, bo `radius-8`. Ô màu 12px nền màu vùng 50% trên `surface`, viền màu vùng 1.5px.
- **Chữ:** tên loại `label-medium`; dòng dưới `label-small` `on-surface-variant`: "6 cây" (cây trên sơ đồ và trên kệ, tính theo vùng của chỗ đặt), hoặc "chưa vẽ" khi không gian chưa có vùng loại đó và phần còn lại cũng không phải loại đó.
- **Chạm:** có đúng một vùng loại đó thì mở `ZoneSheet` của vùng; không có hoặc có nhiều thì chuyển sang chế độ Vẽ vùng. Nhờ vậy không cần chạm trúng một vùng nhỏ trên sơ đồ.
- Màu: `zone-covered` (Mái che), `zone-rain-exposed` (Hứng mưa), `zone-indoor` (Trong nhà). `zone-rain-exposed` và `zone-indoor` dưới 3:1 trên `surface` sáng: luôn có tên vùng bên cạnh.
