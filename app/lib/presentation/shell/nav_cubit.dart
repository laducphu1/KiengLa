import 'package:flutter_bloc/flutter_bloc.dart';

/// Bốn tab có màn hình riêng. Nút "+" ở giữa thanh điều hướng không phải tab:
/// nó mở màn Thêm cây (S5) đè lên tab hiện tại.
enum AppTab { today, collection, spaces, settings }

/// Ứng dụng mở vào Hôm nay (UX1 đã chốt).
class NavCubit extends Cubit<AppTab> {
  NavCubit() : super(AppTab.today);

  void select(AppTab tab) => emit(tab);
}
