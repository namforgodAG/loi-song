# Hướng dẫn bật Màn hình khoá & Dynamic Island (iOS / Android)

Ứng dụng **Lời Sống** đã thiết kế sẵn cầu nối `BackgroundAudioBridge` ([background_audio_bridge.dart](../lib/features/reader/services/tts/background_audio_bridge.dart)) và đồng bộ tự động mọi thông tin khi nghe sách:
- Tên sách, tác giả, chương hiện tại
- Giọng đọc Miền Nam (`Thục Đoan` / `Thùy Dung`…)
- Từ đang đọc theo thời gian thực (`activeWord`)
- Tiến độ chương (`progress`) & tốc độ (`0.75x – 2.0x`)

## 1. Android (chạy nền & màn hình khoá)
Đã cấu hình sẵn quyền trong `android/app/src/main/AndroidManifest.xml`:
- `WAKE_LOCK`
- `FOREGROUND_SERVICE` & `FOREGROUND_SERVICE_MEDIA_PLAYBACK`
- `POST_NOTIFICATIONS`

Khi đóng gói APK đầy đủ có dịch vụ phát nền (`audio_service`), Android sẽ giữ tiếng đọc khi tắt màn hình và hiện trình điều khiển phát/tạm dừng/tua ngay trên màn hình khoá & thanh thông báo.

## 2. iOS (Màn hình khoá & Dynamic Island trên iPhone 14 Pro trở lên)
Đã bật sẵn trong `ios/Runner/Info.plist`:
- `UIBackgroundModes`: `audio`
- `NSSupportsLiveActivities`: `true`

Đã chuẩn bị sẵn 2 file Swift mẫu tại `ios/LoiSongDynamicIsland/`:
- `ReadingAudioAttributes.swift`
- `ReadingLiveActivityWidget.swift`

**3 bước kích hoạt khi xuất bản iPhone (cần máy Mac có Xcode):**
1. Mở `ios/Runner.xcworkspace` bằng Xcode.
2. Chọn **File → New → Target → Widget Extension**, đặt tên `LoiSongDynamicIsland` (bật **Include Live Activity**).
3. Chép nội dung 2 file trong `ios/LoiSongDynamicIsland/` vào target vừa tạo và nối `MethodChannel("vn.hoithanh.loi_song/live_activity")` trong `AppDelegate.swift` tới `Activity<ReadingAudioAttributes>.request(...)`.
