# QuickLog

"Ghi việc khác" trên Hồ sơ cây: năm nút ghi nhanh. Chỉ có khi cây đang nuôi.

Dựng tay từ `_QuickLog` trong `lib/presentation/plant_detail/care_section.dart`.

- Tiêu đề `title-medium` "Ghi việc khác". Bón phân không có ở đây vì đã có nút riêng trên `FertilizeCard`.
- **Nút:** viền `outline-variant`, bo `radius-8`, cao 36px; biểu tượng 18px màu `primary`, chữ `on-surface`. Tưới (`water_drop`), Phun thuốc (`bug_report`), Thay chậu (`yard`), Kiểm tra (`search`), Ghi chú (`edit_note`). Xuống dòng khi hết chỗ.
- Chạm là ghi hôm nay kèm `UndoSnackBar`. Giữ lâu mở `LogSheet` để ghi bù hoặc thêm ghi chú. "Ghi chú" luôn mở `LogSheet` vì cần chữ.
- Dòng gợi ý `body-small` `on-surface-variant`: "Chạm để ghi hôm nay · giữ lâu để ghi bù hoặc thêm ghi chú".
