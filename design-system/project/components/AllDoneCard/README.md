# AllDoneCard

Khi không còn việc nào: thẻ xanh "Xong việc hôm nay" kèm lần bón tới, và danh sách việc đã làm.

Dựng tay từ `_NothingDue` và `_DoneToday` trong `lib/presentation/pages/today_page.dart`.

- **Thẻ:** nền `primary-container`, chữ `on-primary-container`, bo `radius-16`, đệm `space-24`; biểu tượng `eco` 40px; "Xong việc hôm nay" `title-medium`; "Lần bón tới: 15/12/2026 · 4 cây" `body-medium`. Chưa làm việc nào trong ngày thì ghi "Hôm nay không có việc".
- Còn việc thời tiết nhưng không có cây đến hạn bón: không dùng thẻ này, chỉ một dòng `on-surface-variant` "Không có cây nào cần bón phân hôm nay. Lần bón tới: …".
- **Đã làm hôm nay:** tiêu đề mục kèm số việc; mỗi dòng dấu `check` màu `primary`, mô tả `body-medium` ("Bón phân · 2 cây · NPK 20-20-20"), giờ `body-small` bên phải.
