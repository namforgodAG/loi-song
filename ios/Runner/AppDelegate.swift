import AVFoundation
import Flutter
import MediaPlayer
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var liveActivityChannel: FlutterMethodChannel?
  private var remoteCommandsConfigured = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UIApplication.shared.beginReceivingRemoteControlEvents()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    let channel = FlutterMethodChannel(
      name: "vn.hoithanh.loi_song/live_activity",
      binaryMessenger: messenger
    )
    self.liveActivityChannel = channel

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "updateNowPlaying":
        if let args = call.arguments as? [String: Any] {
          self.updateNowPlaying(args: args)
        }
        result(nil)
      case "stopNowPlaying":
        self.clearNowPlaying()
        result(nil)
      case "getAppStorageDir":
        let fm = FileManager.default
        let supportDir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
          ?? fm.urls(for: .documentDirectory, in: .userDomainMask).first
        if let dir = supportDir {
          try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
          result(dir.path)
        } else {
          result(nil)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func configureRemoteCommandsIfNeeded() {
    guard !remoteCommandsConfigured else { return }
    remoteCommandsConfigured = true

    let center = MPRemoteCommandCenter.shared()
    center.playCommand.isEnabled = true
    center.playCommand.addTarget { [weak self] _ in
      self?.sendAction("play")
      return .success
    }

    center.pauseCommand.isEnabled = true
    center.pauseCommand.addTarget { [weak self] _ in
      self?.sendAction("pause")
      return .success
    }

    center.togglePlayPauseCommand.isEnabled = true
    center.togglePlayPauseCommand.addTarget { [weak self] _ in
      self?.sendAction("toggle")
      return .success
    }

    center.nextTrackCommand.isEnabled = true
    center.nextTrackCommand.addTarget { [weak self] _ in
      self?.sendAction("next")
      return .success
    }

    center.previousTrackCommand.isEnabled = true
    center.previousTrackCommand.addTarget { [weak self] _ in
      self?.sendAction("prev")
      return .success
    }
  }

  private func sendAction(_ action: String) {
    DispatchQueue.main.async { [weak self] in
      self?.liveActivityChannel?.invokeMethod("onMediaAction", arguments: action)
    }
  }

  private func updateNowPlaying(args: [String: Any]) {
    configureRemoteCommandsIfNeeded()
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .spokenAudio, options: [.allowBluetooth, .allowAirPlay])
      try session.setActive(true)
    } catch {
      // Giữ an toàn nếu thiết bị không có phần cứng âm thanh (Simulator).
    }

    let bookTitle = (args["bookTitle"] as? String) ?? "Thiên Thư"
    let chapterTitle = (args["chapterTitle"] as? String) ?? bookTitle
    let author = (args["author"] as? String) ?? ""
    let voiceName = (args["voiceName"] as? String) ?? "Thục Đoan"
    let isPlaying = (args["isPlaying"] as? Bool) ?? false
    let speed = (args["speed"] as? Double) ?? 1.0
    let paragraphIndex = max(0, (args["paragraphIndex"] as? Int) ?? 0)
    let totalParagraphs = max(1, (args["totalParagraphs"] as? Int) ?? 1)

    var info: [String: Any] = [
      MPMediaItemPropertyTitle: chapterTitle.isEmpty ? bookTitle : chapterTitle,
      MPMediaItemPropertyArtist: "\(bookTitle) · Giọng \(voiceName)",
      MPMediaItemPropertyAlbumTitle: author.isEmpty ? "Thiên Thư" : author,
      MPMediaItemPropertyPlaybackDuration: Double(totalParagraphs),
      MPNowPlayingInfoPropertyElapsedPlaybackTime: Double(paragraphIndex),
      MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? speed : 0.0,
    ]
    if #available(iOS 10.0, *) {
      info[MPNowPlayingInfoPropertyMediaType] = MPNowPlayingInfoMediaType.audio.rawValue
    }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }

  private func clearNowPlaying() {
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
  }
}
