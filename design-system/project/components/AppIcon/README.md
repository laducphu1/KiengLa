# AppIcon

App icon của Kiểng lá: một lá tim kiểu Philodendron, nửa đốm kem như kiểu đốm "half moon", nghiêng nhẹ, trên nền `brand-forest`.

Vẽ bằng code trong `app/tool/make_app_icon.py` (hướng D2 trên canvas "Kiểng lá – Ý tưởng app icon"), rồi `flutter_launcher_icons` sinh mọi cỡ.

- **Màu:** nền `brand-forest`; lá `brand-leaf`, nửa đốm `brand-cream`; gân giữa và hai gân phụ `primary`. Không đổi màu nền theo chủ đề sáng tối.
- **Hình:** lá chiếm khoảng 74% cạnh icon trên iOS. Android dùng icon adaptive: lớp nền đặc `brand-forest`, lớp lá trong suốt chiếm khoảng 54% để nằm gọn vùng an toàn khi hệ thống bo tròn hay bo vuông, và một bản một màu cho icon theo chủ đề (Android 13+).
- **Cỡ nhỏ:** vẫn đọc ra hình lá ở 40px (Cài đặt, thông báo); không thêm chữ hay chi tiết nhỏ hơn hai gân phụ.
- Ảnh gốc 1024px nằm trong nhóm tài sản Logo (`assets/Logo/app-icon.png`). Không vẽ lại bằng tay trong bản thiết kế: dùng ảnh này.
