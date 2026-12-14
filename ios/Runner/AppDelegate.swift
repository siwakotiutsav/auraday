import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var oauthChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AuraDayOAuth") {
      oauthChannel = FlutterMethodChannel(
        name: "com.auraday/oauth_callback",
        binaryMessenger: registrar.messenger()
      )
    }
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    let urlString = url.absoluteString
    if urlString.hasPrefix("com.googleusercontent.apps.") ||
      urlString.hasPrefix("com.auraday.app:") {
      oauthChannel?.invokeMethod("onOAuthRedirect", arguments: urlString)
      return true
    }
    return super.application(app, open: url, options: options)
  }
}
