# TodayHeader

Đầu màn Hôm nay: ngày giờ, chữ "Hôm nay" lớn căn trái, rồi dòng đếm việc kèm thanh tiến độ.

Dựng tay từ `TodayPage` (AppBar) và `_Progress` trong `lib/presentation/pages/today_page.dart`.

- **Ngày giờ:** `body-small` `on-surface-variant`, dạng "Thứ Bảy, 12/12/2026 · 17:05".
- **Tiêu đề:** 24px đậm 600, căn trái cả trên iOS (`centerTitle: false`); cao thanh tiêu đề 76px.
- **Đếm việc:** tổng = việc chưa làm (việc thời tiết chưa xác nhận + cây đến hạn bón) + việc đã làm hôm nay. Chữ "6 việc · đã xong 1", "3 việc · đã xong hết", hoặc "Chưa có việc" khi tổng là 0 (khi đó không có thanh).
- **Thanh tiến độ:** cao 6px, bo `radius-full`, nền `surface-container-high`, phần đã xong `primary`.
