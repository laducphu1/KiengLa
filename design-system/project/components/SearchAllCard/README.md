# SearchAllCard

Thẻ dưới kết quả tìm kiếm, mời tìm cả cây đã chết hoặc đã bán, tặng.

Dựng tay từ `_SearchAllCard` trong `lib/presentation/pages/collection_page.dart`.

- Hiện khi ô tìm có chữ và bộ lọc không phải "Tất cả", kể cả khi đã có kết quả.
- Nền `surface-container-high`, bo `radius-12`; "Không thấy cây cần tìm?" `title-small`; "Tìm cả cây đã chết hoặc đã bán, tặng:" `body-small`; nút viền "Tìm trong tất cả cây" chuyển bộ lọc sang "Tất cả".
- Vì sao có: mặc định chỉ tìm trong cây đang nuôi, nên cây đã chết dễ bị "mất" khi tìm lại để xem nhật ký.
