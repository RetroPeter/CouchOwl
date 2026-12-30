import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Freier Platz für den Puffer des Players auf dem Gerät
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CouchOwlStorage") else {
      return
    }
    FlutterMethodChannel(name: "couchowl/storage", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "freeBytes", let path = call.arguments as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        let values = try? URL(fileURLWithPath: path)
          .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        result(values?.volumeAvailableCapacityForImportantUsage)
      }
  }
}
