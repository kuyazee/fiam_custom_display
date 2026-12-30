import Flutter
import UIKit
import fiam_custom_display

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
    // With GoogleService-Info.plist, firebase_core configures Firebase during registration.
    // Repeat this call after configuring a named app. Firebase can show its own UI
    // until this succeeds or Dart attaches. With Dart-only setup it returns false.
    FiamCustomDisplayPlugin.prepareForFlutter()
  }
}
