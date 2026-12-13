import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/repositories.dart';

sealed class SessionState extends Equatable {
  const SessionState();

  @override
  List<Object?> get props => const [];
}

class SessionLoading extends SessionState {
  const SessionLoading();
}

class SessionReady extends SessionState {
  const SessionReady({
    required this.userId,
    required this.isAnonymous,
    required this.repositories,
  });

  final String userId;
  final bool isAnonymous;
  final Repositories repositories;

  @override
  List<Object?> get props => [userId, isAnonymous, repositories];
}

class SessionError extends SessionState {
  const SessionError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// Đăng nhập (ẩn danh nếu cần) rồi mở các kho dữ liệu của người dùng.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit(this._backend) : super(const SessionLoading());

  final Backend _backend;

  Future<void> start() async {
    emit(const SessionLoading());
    try {
      final uid = await _backend.auth.ensureSignedIn();
      emit(SessionReady(
        userId: uid,
        isAnonymous: _backend.auth.isAnonymous,
        repositories: _backend.repositoriesFor(uid),
      ));
    } catch (_) {
      // Lỗi hay gặp nhất: lần mở đầu tiên chưa có mạng để tạo tài khoản.
      emit(const SessionError(
          'Không đăng nhập được. Lần mở đầu tiên cần có mạng; hãy kiểm tra kết nối rồi thử lại.'));
    }
  }
}
