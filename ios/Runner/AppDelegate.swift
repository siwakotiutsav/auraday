import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, AVAudioPlayerDelegate {
  private var oauthChannel: FlutterMethodChannel?
  private var deviceChannel: FlutterMethodChannel?
  private var activePlayer: AVAudioPlayer?
  private var pendingPlayResult: FlutterResult?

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
      deviceChannel = FlutterMethodChannel(
        name: "com.koshira.app/device",
        binaryMessenger: registrar.messenger()
      )
      deviceChannel?.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(false)
          return
        }
        switch call.method {
        case "getAppCacheDir":
          let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
          result(url?.path ?? NSTemporaryDirectory())
        case "playWavFile":
          let args = call.arguments as? [String: Any]
          if let path = args?["path"] as? String {
            self.playWavFile(path: path, result: result)
          } else {
            result(false)
          }
        case "stopWavFile":
          self.stopActivePlayer(completed: false)
          result(true)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  private func stopActivePlayer(completed: Bool) {
    activePlayer?.stop()
    activePlayer = nil
    if let pending = pendingPlayResult {
      pendingPlayResult = nil
      pending(completed)
    }
  }

  private func playWavFile(path: String, result: @escaping FlutterResult) {
    stopActivePlayer(completed: false)
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
      try session.setActive(true)
      let url = URL(fileURLWithPath: path)
      let player = try AVAudioPlayer(contentsOf: url)
      player.delegate = self
      player.prepareToPlay()
      if player.play() {
        activePlayer = player
        pendingPlayResult = result
      } else {
        result(false)
      }
    } catch {
      result(false)
    }
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    stopActivePlayer(completed: flag)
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
