#if canImport(ActivityKit)
import ActivityKit
import Foundation

/// Dữ liệu đồng bộ giữa Flutter (`BackgroundAudioBridge`) và
/// Dynamic Island / Màn hình khoá trên iOS 16.1+.
struct ReadingAudioAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var chapterTitle: String
        var voiceName: String
        var activeWord: String
        var isPlaying: Bool
        var progress: Double
        var speed: Double
    }

    var bookTitle: String
    var author: String
}
#endif
