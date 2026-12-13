import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    registerSystemChannel()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// kiengla/system: mở trang của ứng dụng trong Cài đặt (bật lại thông báo).
  private func registerSystemChannel() {
    guard let registrar = registrar(forPlugin: "KiengLaSystem") else { return }
    let channel = FlutterMethodChannel(name: "kiengla/system", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "openAppSettings" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let url = URL(string: UIApplication.openSettingsURLString) else {
        result(false)
        return
      }
      UIApplication.shared.open(url) { opened in result(opened) }
    }
  }
}
