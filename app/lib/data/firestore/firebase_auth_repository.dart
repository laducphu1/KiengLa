import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../domain/repositories/repositories.dart';

/// Đăng nhập bằng Firebase Auth: ẩn danh, email/mật khẩu, Google, số điện thoại.
///
/// Đang dùng ẩn danh mà tạo tài khoản (email mới, Google, số điện thoại) thì nối
/// vào tài khoản ẩn danh để giữ nguyên dữ liệu dưới users/{uid}.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, {String? googleClientId}) : _googleClientId = googleClientId;

  final FirebaseAuth _auth;
  final String? _googleClientId;
  Future<void>? _googleReady;

  @override
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? true;

  @override
  String? get accountLabel {
    final u = _auth.currentUser;
    if (u == null || u.isAnonymous) return null;
    return u.email ?? u.phoneNumber ?? u.displayName;
  }

  /// Lần mở đầu tiên cần mạng để tạo tài khoản ẩn danh; những lần sau Firebase
  /// giữ phiên trên máy nên chạy được khi mất mạng.
  @override
  Future<String> ensureSignedIn() async {
    final existing = _auth.currentUser;
    if (existing != null) return existing.uid;
    final cred = await _guard(_auth.signInAnonymously);
    return cred.user!.uid;
  }

  @override
  Future<String> signInWithEmail(String email, String password) async {
    final cred = await _guard(() => _auth.signInWithEmailAndPassword(email: email.trim(), password: password));
    return cred.user!.uid;
  }

  @override
  Future<String> createAccountWithEmail(String email, String password) async {
    final anon = _anonymousUser;
    final cred = await _guard(() => anon != null
        ? anon.linkWithCredential(EmailAuthProvider.credential(email: email.trim(), password: password))
        : _auth.createUserWithEmailAndPassword(email: email.trim(), password: password));
    return cred.user!.uid;
  }

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<String> signInWithGoogle() async {
    _googleReady ??= GoogleSignIn.instance.initialize(clientId: _googleClientId);
    await _googleReady;
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthFailure('cancelled', 'Đã huỷ đăng nhập Google.');
      }
      throw AuthFailure('google', 'Không đăng nhập được bằng Google (${e.code.name}).');
    }
    final credential = GoogleAuthProvider.credential(idToken: account.authentication.idToken);
    return _signInOrLink(credential);
  }

  @override
  Future<String?> sendPhoneCode(String phoneNumber) {
    final done = Completer<String?>();
    _auth
        .verifyPhoneNumber(
          phoneNumber: phoneNumber,
          // Android đôi khi tự đọc được mã: đăng nhập luôn, không cần nhập.
          verificationCompleted: (credential) async {
            try {
              await _signInOrLink(credential);
              if (!done.isCompleted) done.complete(null);
            } catch (e) {
              if (!done.isCompleted) done.completeError(e);
            }
          },
          verificationFailed: (e) {
            if (!done.isCompleted) done.completeError(_failure(e));
          },
          codeSent: (verificationId, _) {
            if (!done.isCompleted) done.complete(verificationId);
          },
          codeAutoRetrievalTimeout: (_) {},
        )
        .catchError((Object e) {
      if (!done.isCompleted) done.completeError(e is FirebaseAuthException ? _failure(e) : e);
    });
    return done.future;
  }

  @override
  Future<String> confirmPhoneCode(String verificationId, String code) =>
      _signInOrLink(PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code.trim()));

  @override
  Future<void> signOut() async {
    if (_googleReady != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Chưa từng đăng nhập Google trên máy này: không có gì để thoát.
      }
    }
    await _auth.signOut();
  }

  User? get _anonymousUser {
    final u = _auth.currentUser;
    return u != null && u.isAnonymous ? u : null;
  }

  /// Nối vào tài khoản ẩn danh; tài khoản đó đã có chủ thì đăng nhập vào nó.
  Future<String> _signInOrLink(AuthCredential credential) async {
    final anon = _anonymousUser;
    if (anon != null) {
      try {
        return (await anon.linkWithCredential(credential)).user!.uid;
      } on FirebaseAuthException catch (e) {
        if (e.code != 'credential-already-in-use' && e.code != 'email-already-in-use') throw _failure(e);
        final existing = e.credential ?? credential;
        return (await _guard(() => _auth.signInWithCredential(existing))).user!.uid;
      }
    }
    return (await _guard(() => _auth.signInWithCredential(credential))).user!.uid;
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  static AuthFailure _failure(FirebaseAuthException e) => AuthFailure(e.code, switch (e.code) {
        'invalid-email' => 'Email không hợp lệ.',
        'user-disabled' => 'Tài khoản này đã bị khoá.',
        'user-not-found' || 'wrong-password' || 'invalid-credential' =>
          'Email hoặc mật khẩu không đúng.',
        'email-already-in-use' || 'credential-already-in-use' =>
          'Email này đã có tài khoản. Hãy đăng nhập thay vì tạo mới.',
        'weak-password' => 'Mật khẩu cần ít nhất 6 ký tự.',
        'too-many-requests' => 'Thử quá nhiều lần. Đợi vài phút rồi thử lại.',
        'network-request-failed' => 'Không có mạng. Kiểm tra kết nối rồi thử lại.',
        'invalid-phone-number' => 'Số điện thoại không hợp lệ.',
        'invalid-verification-code' => 'Mã xác nhận không đúng.',
        'session-expired' => 'Mã đã hết hạn. Gửi lại mã mới.',
        'quota-exceeded' || 'billing-not-enabled' =>
          'Chưa gửi được SMS: dự án Firebase cần gói Blaze để gửi tin nhắn thật.',
        'operation-not-allowed' => 'Cách đăng nhập này chưa được bật trong Firebase.',
        _ => 'Không đăng nhập được (${e.code}).',
      });
}
