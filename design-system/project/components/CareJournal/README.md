# CareJournal

Nhật ký chăm sóc trên Hồ sơ cây: mới nhất trước, nhóm theo tháng, dạng dòng thời gian.

Dựng tay từ `_Journal` và `_JournalRow` trong `lib/presentation/plant_detail/care_section.dart`.

- **Tiêu đề:** "Nhật ký" `title-medium`, bên phải số ghi chép `body-small` `on-surface-variant` ("12 ghi chép").
- **Tháng:** `label-medium` `on-surface-variant` "Tháng 12/2026".
- **Một ghi chép:** chấm tròn 36px nền `secondary-container`, biểu tượng 18px theo loại việc (`eco` cho bón phân, như `QuickLog` cho các việc khác); đường nối 2px `outline-variant` xuống ghi chép sau, trừ ghi chép cuối tháng. Chữ: việc `body-large` ("Bón phân · NPK 20-20-20"), thời điểm `body-small` `on-surface-variant` ("24/11 17:20 · cùng 2 cây khác · từ bản tin"), ghi chú `body-medium` nếu có.
- Hiện 5 ghi chép gần nhất, rồi nút chữ "Xem thêm N ghi chép".
- **Xoá:** giữ lâu một ghi chép để mở hộp xác nhận; ghi chép gồm nhiều cây thì nói rõ xoá cho cả mấy cây. Không có thùng rác trên từng dòng. Dòng gợi ý cuối: "Giữ lâu một ghi chép để xoá."
- **Chưa có ghi chép:** ô viền `outline-variant` bo `radius-12`: "Chưa có ghi chép. Mỗi lần chạm Xong ở Hôm nay hoặc các nút ở trên đều ghi vào đây." Cây không còn nuôi chỉ ghi "Chưa có ghi chép."
