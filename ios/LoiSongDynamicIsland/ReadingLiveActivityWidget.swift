#if canImport(WidgetKit) && canImport(ActivityKit)
import ActivityKit
import SwiftUI
import WidgetKit

/// Giao diện **Dynamic Island** (khi mở app khác song song) & **Màn hình khoá**
/// cho ứng dụng đọc sách Thiên Thư (iOS 16.1+).
struct ReadingLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ReadingAudioAttributes.self) { context in
            // Màn hình khoá (Lock Screen) / Notification Banner
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "book.fill")
                        .foregroundColor(Color(red: 0.18, green: 0.29, blue: 0.37))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(context.attributes.bookTitle)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Text("\(context.state.chapterTitle) · \(context.state.voiceName)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(String(format: "%.2gx", context.state.speed))
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.14))
                        .clipShape(Capsule())
                }
                if !context.state.activeWord.isEmpty {
                    Text("Đang đọc: “\(context.state.activeWord)”")
                        .font(.caption)
                        .italic()
                        .foregroundColor(.primary.opacity(0.82))
                }
                ProgressView(value: context.state.progress)
                    .tint(Color(red: 0.18, green: 0.29, blue: 0.37))
            }
            .padding(14)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "headphones")
                        .foregroundColor(Color(red: 0.83, green: 0.67, blue: 0.41))
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(String(format: "%.2gx", context.state.speed))
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(context.attributes.bookTitle)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                        Text(context.state.activeWord.isEmpty
                             ? context.state.voiceName
                             : "“\(context.state.activeWord)”")
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.75))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(value: context.state.progress)
                        .tint(Color(red: 0.83, green: 0.67, blue: 0.41))
                        .padding(.horizontal, 8)
                }
            } compactLeading: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundColor(Color(red: 0.83, green: 0.67, blue: 0.41))
            } compactTrailing: {
                Text("\(Int(context.state.progress * 100))%")
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.white)
            } minimal: {
                Image(systemName: "book.fill")
                    .foregroundColor(Color(red: 0.83, green: 0.67, blue: 0.41))
            }
        }
    }
}
#endif
