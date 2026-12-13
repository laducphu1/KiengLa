# FertilizeCard

Thẻ bón phân trên Hồ sơ cây, ngay dưới tên. Chỉ có khi cây đang nuôi.

Dựng tay từ `_FertilizeCard` trong `lib/presentation/plant_detail/care_section.dart`; ghi việc qua `quickFertilize` và `logWithOptions` trong `lib/presentation/care/care_widgets.dart`.

- **Khung:** `kl-card` (nền `surface-container-low`, bo `radius-12`, bóng thẻ), đệm 16px.
- **Hàng đầu:** `eco` và "Bón phân" `label-large` `on-surface-variant`; bên phải chu kỳ `body-small` "Mỗi 14 ngày · mặc định" (hoặc "theo vùng", "riêng cây này"). Chu kỳ dài thì xuống dòng, canh phải.
- **Trạng thái:** 22/28: "Quá hạn 5 ngày" màu `error`, "Đến hạn hôm nay", "Còn 13 ngày" màu `on-surface`. Dưới là `body-medium` `on-surface-variant`: "Lần gần nhất 24/11 · NPK 20-20-20", "Chưa bón lần nào", hoặc thêm "· lần tới 26/12" khi chưa đến hạn.
- **Nút:** "Bón phân hôm nay" (`check`): `primary` khi đến hạn hoặc quá hạn, tonal khi chưa đến hạn. Chạm là ghi ngay kèm `UndoSnackBar`; giữ lâu mở `LogSheet`. "Đổi chu kỳ" (`tune`) là nút chữ, mở hộp thoại chu kỳ.
