import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../data/firestore/firebase_backend.dart';
import '../data/in_memory/in_memory_backend.dart';
import '../domain/repositories/repositories.dart';
import 'app.dart';
import 'env.dart';

/// Chọn nơi lưu dữ liệu cho môi trường rồi chạy ứng dụng.
Future<void> bootstrap(AppEnv env) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final backend = await _createBackend(env);
    runApp(KiengLaApp(env: env, backend: backend));
  } catch (e) {
    runApp(StartupErrorApp(message: '$e'));
  }
}

Future<Backend> _createBackend(AppEnv env) async {
  final FirebaseOptions options;
  try {
    options = env.firebaseOptions();
  } on UnsupportedError {
    if (env.isDev) return InMemoryBackend();
    rethrow;
  }
  await Firebase.initializeApp(options: options);
  // Bộ nhớ đệm ngoại tuyến (NFR14). Trên di động mặc định đã bật; ghi rõ để
  // không phụ thuộc mặc định của thư viện.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  final support = await getApplicationSupportDirectory();
  return FirebaseBackend(
    label: 'Firebase (${env.name})',
    googleClientId: options.iosClientId,
    photosRoot: Directory('${support.path}/photos'),
  );
}

class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Không khởi động được ứng dụng.\n\n$message'),
            ),
          ),
        ),
      );
}
