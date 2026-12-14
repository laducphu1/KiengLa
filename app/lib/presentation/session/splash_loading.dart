import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Màu nền màn khởi động, trùng nền app icon và splash tĩnh của iOS/Android.
const splashBackground = Color(0xFF173A19);

/// Màn chờ khi mở app (đăng nhập, tải cài đặt).
///
/// Nối tiếp splash tĩnh: cùng nền, cùng ảnh lá ở đúng giữa màn hình, nên khi
/// Flutter vẽ khung đầu tiên người dùng không thấy gì xê dịch. Nếu phải chờ quá
/// [slowAfter] mới hiện thêm tên app, thanh tiến trình và dòng chữ, để lần mở
/// nhanh không bị nháy chữ.
class SplashLoading extends StatefulWidget {
  const SplashLoading({super.key, this.slowAfter = const Duration(seconds: 1)});

  final Duration slowAfter;

  @override
  State<SplashLoading> createState() => _SplashLoadingState();
}

class _SplashLoadingState extends State<SplashLoading> {
  late final Timer _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.slowAfter, () => setState(() => _slow = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xFFF3EFD9);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: splashBackground,
        body: LayoutBuilder(
          builder: (context, box) => Stack(
            children: [
              Center(
                child: Image.asset(
                  'assets/splash/leaf.png',
                  width: 144,
                  height: 144,
                  semanticLabel: 'Kiểng lá',
                ),
              ),
              // Chỉ dựng khi đã chờ lâu: thanh tiến trình chạy mãi, dựng sẵn (dù
              // trong suốt) thì lần mở nhanh cũng tốn khung hình vô ích.
              if (_slow)
                TweenAnimationBuilder<double>(
                  key: const Key('splash-slow'),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 300),
                  builder: (context, t, child) =>
                      Opacity(opacity: t, child: child),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: box.maxHeight / 2 + 98,
                        child: Text(
                          'Kiểng lá',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                color: cream,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 88,
                        child: Column(
                          children: [
                            SizedBox(
                              width: 120,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  minHeight: 4,
                                  color: const Color(0xFFA1D39A),
                                  backgroundColor: cream.withValues(alpha: 0.2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Đang mở vườn của bạn…',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: const Color(0xFFC9D6C2)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
