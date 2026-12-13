# PhotoField

Ô ảnh ở đầu màn Thêm cây và Sửa cây. Ảnh là trường bắt buộc.

Dựng tay từ `_PhotoField` trong `lib/presentation/plant_form/plant_form_page.dart`.

- **Khung:** cao 268px, bo `radius-12`.
- **Chưa có ảnh:** nền `surface-container-low`, viền `outline`; `photo_camera` 40px màu `primary`, "Ảnh cây" `title-medium`, dòng phụ `body-small` "Chụp ngay, hoặc lấy ảnh người bán gửi qua Zalo". Hai nút đặt ngay trong ô, không mở bảng chọn: tonal "Chụp ảnh" (`photo_camera`) và viền "Thư viện" (`photo_library`).
- **Đã có ảnh:** ảnh phủ kín, cắt vừa ô. Nút nổi "Đổi ảnh" góc dưới phải, nền `surface` 88%, mở bảng chọn Chụp ảnh / Chọn từ thư viện.
- **Đang xử lý ảnh:** vòng xoay ở giữa; nút Lưu bị khoá.
