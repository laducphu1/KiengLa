# FertilizeNote

Ghi chú đặt ngay trên các nhóm bón phân khi thời tiết khuyên hoãn, bón bù hoặc tránh nắng gắt.

Dựng tay từ `_FertilizeNote` trong `lib/presentation/pages/today_page.dart`.

- Nền `surface-container-high`, bo `radius-12`; biểu tượng ô dù 20px màu `tertiary`.
- Dòng chính `body-medium` là hành động + lý do: "Hoãn bón phân: dự báo mưa 48 mm trong 24 giờ tới".
- Dòng phụ `body-small` `on-surface-variant`: "Đã bón rồi thì vẫn ghi bình thường."
- Chỉ hiện khi có cây đến hạn bón; không chặn nút "Xong". Nền xám (không dùng màu) để không tranh chú ý với thẻ thời tiết.
