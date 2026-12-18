import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, AVAudioPlayerDelegate, FlutterStreamHandler {
  private var oauthChannel: FlutterMethodChannel?
  private var deviceChannel: FlutterMethodChannel?
  private var micEventChannel: FlutterEventChannel?
  private var activePlayer: AVAudioPlayer?
  private var pendingPlayResult: FlutterResult?
  private var audioEngine: AVAudioEngine?
  private var micEventSink: FlutterEventSink?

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
      micEventChannel = FlutterEventChannel(
        name: "com.koshira.app/mic_stream",
        binaryMessenger: registrar.messenger()
      )
      micEventChannel?.setStreamHandler(self)

      deviceChannel?.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(false)
          return
        }
        switch call.method {
        case "getAppCacheDir":
          let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
          result(url?.path ?? NSTemporaryDirectory())
        case "requestVoicePermissions":
          AVAudioSession.sharedInstance().requestRecordPermission { granted in
            DispatchQueue.main.async {
              result(granted)
            }
          }
        case "hasMicrophonePermission":
          result(AVAudioSession.sharedInstance().recordPermission == .granted)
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

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stopMicCapture()
    guard AVAudioSession.sharedInstance().recordPermission == .granted else {
      return FlutterError(code: "PERMISSION_DENIED", message: "Microphone permission not granted", details: nil)
    }
    micEventSink = events
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetooth])
      try session.setActive(true)

      let engine = AVAudioEngine()
      let inputNode = engine.inputNode
      let inputFormat = inputNode.outputFormat(forBus: 0)
      guard let targetFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true),
            let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
        return FlutterError(code: "FORMAT_ERROR", message: "Could not configure 16kHz audio converter", details: nil)
      }

      inputNode.installTap(onBus: 0, bufferSize: 1600, format: inputFormat) { [weak self] buffer, _ in
        guard let self = self, let sink = self.micEventSink else { return }
        let frameCapacity = AVAudioFrameCount(Double(buffer.frameLength) * (16000.0 / inputFormat.sampleRate)) + 16
        guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: frameCapacity) else { return }
        var error: NSError?
        var provided = false
        converter.convert(to: converted, error: &error) { _, outStatus in
          if provided {
            outStatus.pointee = .noDataNow
            return nil
          }
          provided = true
          outStatus.pointee = .haveData
          return buffer
        }
        if error == nil, let ch = converted.int16ChannelData {
          let byteCount = Int(converted.frameLength) * 2
          let data = Data(bytes: ch[0], count: byteCount)
          DispatchQueue.main.async {
            sink(FlutterStandardTypedData(bytes: data))
          }
        }
      }
      engine.prepare()
      try engine.start()
      audioEngine = engine
      return nil
    } catch {
      stopMicCapture()
      return FlutterError(code: "MIC_ERROR", message: error.localizedDescription, details: nil)
    }
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stopMicCapture()
    return nil
  }

  private func stopMicCapture() {
    audioEngine?.inputNode.removeTap(onBus: 0)
    audioEngine?.stop()
    audioEngine = nil
    micEventSink = nil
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
