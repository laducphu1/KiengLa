# WeatherCard

Thẻ thời tiết 24 giờ tới ở đầu Hôm nay; màu nền cho biết hôm nay thời tiết có đòi việc hay không.

Dựng tay từ `WeatherCard` trong `lib/presentation/pages/today_weather.dart`.

- **Có việc theo thời tiết** (ít nhất một lời khuyên được nhắc): nền `tertiary-container`, chữ `on-tertiary-container`. Tiêu đề là tên quy tắc ("Mưa lớn"; nhiều quy tắc nối bằng " · "), dưới là lý do có số đo.
- **Giữa đợt, hôm nay không nhắc** (quy tắc v2): nền `surface-container-high`. Tiêu đề "Đang trong đợt mưa kéo dài", dòng "Mưa 6 ngày liên tiếp, 10/12 đến 15/12. Hôm nay không có việc thêm."
- **Bình thường:** nền `surface-container-high`, tiêu đề "Thời tiết bình thường", dòng "Không có việc thêm vì thời tiết."
- **Ba ô số đo:** nền `surface-container-lowest`, bo `radius-8`; nhãn `label-small` ("Mưa", "Cao nhất", "Độ ẩm thấp"), giá trị `title-medium` ("48 mm", "24°C", "92%").
- **Chân thẻ:** "Huế · cập nhật 15:00", `label-small`.
- **Thiếu dữ liệu hoặc dự báo cũ hơn 12 giờ:** thẻ viền `outline`, không nền; biểu tượng `cloud_off`; "Chưa có dữ liệu thời tiết" và câu nói rõ việc theo lịch vẫn hiện, tự kiểm tra trời trước khi bón.
- Bo `radius-16`, đệm `space-16`, biểu tượng 32px: `thunderstorm` cho mưa, `wb_sunny` cho nắng nóng, `wb_cloudy` khi bình thường.
