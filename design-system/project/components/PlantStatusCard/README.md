# PlantStatusCard

Thẻ trạng thái của cây không còn nuôi, ngay dưới tên trên Hồ sơ cây. Thay chỗ của `FertilizeCard` và `QuickLog`.

Dựng tay từ `_StatusCard` trong `lib/presentation/plant_detail/plant_detail_page.dart`.

- **Khung:** nền `surface-container-high`, bo `radius-12`, đệm 16px, không bóng.
- **Nhãn:** "Đã chết" hoặc "Đã bán/tặng", `label-small` trên `inverse-surface`, bo `radius-8` (cùng kiểu nhãn trên `PlantCard`).
- **Lời giải thích** `body-medium`: "Hồ sơ giữ lại để xem nhật ký và rút kinh nghiệm. Cây không còn nhận việc và không có trong bản tin." (đã bán/tặng: "Hồ sơ giữ lại để tra cứu. …").
- **Nút** viền "Đánh dấu đang nuôi" (`restore`): đổi lại ngay, không cần mở menu.
