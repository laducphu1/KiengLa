# ChoiceChips

Nhóm chip chọn một: ngày mua và chỗ đặt trên màn Thêm cây; ngày làm và loại phân trên `LogSheet`.

Dựng tay từ `_ChipGroup`, `_PurchaseDateField` và `_PlaceField` trong `lib/presentation/plant_form/plant_form_page.dart`.

- **Nhóm:** tiêu đề `label-large` `on-surface-variant`, chip cách nhau 8px, xuống dòng khi hết chỗ, dòng giải thích `body-small` nếu cần.
- **Chip:** cao 32px, bo `radius-8`, viền `outline-variant`. Đang chọn: nền `secondary-container` kèm dấu tích.
- **Ngày mua:** "Hôm nay" (mặc định), "Hôm qua", "Chọn ngày…" (`calendar_today`); chọn ngày khác thì chip cuối hiện ngày đó. Không chọn được ngày sau hôm nay.
- **Đặt ở đâu** (chỉ khi thêm, chỉ khi có không gian): mỗi vùng một chip "Ban công · Mái che", phần còn lại của không gian một chip "Ban công · Hứng mưa", rồi "Để sau" (mặc định). Chấm màu vùng 10px nằm trong chữ của chip, để dấu tích không che nó. Giải thích: "Chọn vùng để lời khuyên mưa nắng đúng chỗ. Chỉnh vị trí chính xác sau trong Không gian."
