# ZoneSheet

Bảng trượt chọn loại vùng. Hai dạng: chọn loại cho vùng vừa vẽ, và sửa một vùng đã có.

Dựng tay từ `showZoneSheet` và `ConditionSwatch` trong `lib/presentation/spaces/space_dialogs.dart`; mở từ `lib/presentation/pages/spaces_page.dart`.

- **Khung:** bảng trượt có tay nắm, nền `surface-container-low`, bo trên `radius-28`, đệm hai bên `space-24`. Tiêu đề `title-large`.
- **Vùng mới:** tiêu đề "Vùng này là", một dòng giải thích "Lời khuyên mưa, nắng cho cây trong vùng dựa vào lựa chọn này.", rồi ba lựa chọn: ô màu 24px, tên loại, mô tả `body-medium` `on-surface-variant` ("Có mái, mưa không rơi thẳng vào chậu", "Mưa rơi thẳng vào chậu", "Trong nhà, không chịu mưa nắng"). Nút "Huỷ" bên phải.
- **Sửa vùng:** tên vùng, "6 cây trong vùng"; "Loại vùng" với nút chia ba (chọn loại khác là lưu ngay); "Ghi bón phân cho cả vùng" (`water_drop`) với "6 cây, tính là bón hôm nay"; "Chu kỳ bón phân của vùng" (`calendar_today`) với chu kỳ hiện tại và mũi tên; đường kẻ; "Xoá vùng này" màu `error` với dòng phụ `on-surface-variant` "Cây vẫn ở chỗ cũ, theo loại của phần còn lại".
- Ở màn thiết lập lần đầu chỉ có phần đổi loại và xoá, không có mục bón phân.
