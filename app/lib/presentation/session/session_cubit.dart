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

/// Chưa có phiên: hiện màn đăng nhập (có "Bỏ qua" để dùng ẩn danh).
class SessionSignedOut extends SessionState {
  const SessionSignedOut();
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

/// Mở phiên đã có (Firebase giữ phiên trên máy), hoặc chờ người dùng đăng nhập.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit(this._backend) : super(const SessionLoading());

  final Backend _backend;

  AuthRepository get auth => _backend.auth;

  /// Lúc mở app: có phiên thì vào luôn, chưa có thì hiện màn đăng nhập.
  Future<void> start() async {
    emit(const SessionLoading());
    if (_backend.auth.currentUserId == null) {
      emit(const SessionSignedOut());
    } else {
      refresh();
    }
  }

  /// "Bỏ qua": dùng tài khoản ẩn danh.
  Future<void> skip() async {
    emit(const SessionLoading());
    try {
      await _backend.auth.ensureSignedIn();
      refresh();
    } catch (_) {
      // Lỗi hay gặp nhất: lần mở đầu tiên chưa có mạng để tạo tài khoản.
      emit(const SessionError(
          'Không vào được. Lần mở đầu tiên cần có mạng; hãy kiểm tra kết nối rồi thử lại.'));
    }
  }

  /// Gọi sau khi đăng nhập, tạo hoặc nối tài khoản: đọc lại người dùng hiện tại.
  /// Cùng ID (nối tài khoản ẩn danh) thì giữ nguyên kho dữ liệu đang mở.
  void refresh() {
    final uid = _backend.auth.currentUserId;
    if (uid == null) {
      emit(const SessionSignedOut());
      return;
    }
    final current = state;
    emit(SessionReady(
      userId: uid,
      isAnonymous: _backend.auth.isAnonymous,
      repositories: current is SessionReady && current.userId == uid
          ? current.repositories
          : _backend.repositoriesFor(uid),
    ));
  }

  Future<void> signOut() async {
    await _backend.auth.signOut();
    emit(const SessionSignedOut());
  }
}
