import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import 'models/video_lesson.dart';
import 'services/video_progress_storage.dart';

/// Trình phát video tích hợp cho bài học Nhóm nhỏ và Thư viện.
/// - Hỗ trợ chuẩn hóa 3 nguồn: YouTube / Vimeo / HLS.
/// - Tự động lưu và tiếp tục xem từ vị trí cũ (qua VideoProgressStorage).
/// - Ở bản phát hành thật, thay vùng khung phát bằng widget `video_player`
///   hoặc `youtube_player_flutter` mà giữ nguyên toàn bộ giao diện & bộ nhớ tiến độ.
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key, required this.lesson});

  final VideoLesson lesson;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  int _positionSeconds = 0;
  bool _isPlaying = false;
  bool _restored = false;
  double _speed = 1.0;
  Timer? _tickTimer;

  static const List<double> _speedOptions = [0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    _restorePosition();
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    VideoProgressStorage.saveSeconds(widget.lesson.id, _positionSeconds);
    super.dispose();
  }

  Future<void> _restorePosition() async {
    final saved = await VideoProgressStorage.loadSeconds(widget.lesson.id);
    if (!mounted) return;
    setState(() {
      _positionSeconds = saved.clamp(0, widget.lesson.durationSeconds);
      _restored = saved > 0;
    });
  }

  void _togglePlay() {
    setState(() => _isPlaying = !_isPlaying);
    _tickTimer?.cancel();
    if (_isPlaying) {
      final intervalMs = (1000 / _speed).round().clamp(250, 2000);
      _tickTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
        if (!mounted) return;
        if (_positionSeconds + 1 < widget.lesson.durationSeconds) {
          setState(() => _positionSeconds++);
          if (_positionSeconds % 5 == 0) {
            VideoProgressStorage.saveSeconds(
              widget.lesson.id,
              _positionSeconds,
            );
          }
        } else {
          _tickTimer?.cancel();
          setState(() => _isPlaying = false);
          VideoProgressStorage.saveSeconds(widget.lesson.id, 0);
        }
      });
    } else {
      VideoProgressStorage.saveSeconds(widget.lesson.id, _positionSeconds);
    }
  }

  void _seekTo(int seconds) {
    final clamped = seconds.clamp(0, widget.lesson.durationSeconds);
    setState(() => _positionSeconds = clamped);
    VideoProgressStorage.saveSeconds(widget.lesson.id, clamped);
  }

  void _cycleSpeed() {
    final idx = _speedOptions.indexOf(_speed);
    final next = _speedOptions[(idx + 1) % _speedOptions.length];
    setState(() => _speed = next);
    if (_isPlaying) {
      _togglePlay();
      _togglePlay();
    }
  }

  Future<void> _openSourceUrl() async {
    final uri = Uri.tryParse(widget.lesson.url);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final lesson = widget.lesson;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(
          lesson.sourceType.label,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        actions: [
          IconButton(
            tooltip: 'Mở nguồn video gốc',
            icon: const Icon(Icons.open_in_browser_rounded),
            onPressed: _openSourceUrl,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          // Khung trình phát video 16:9
          ClipRRect(
            borderRadius: AppSpacing.cardRadius,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1E2D38), Color(0xFF10171D)],
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: AppSpacing.pillRadius,
                        ),
                        child: Text(
                          lesson.sourceType.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.92),
                        foregroundColor: const Color(0xFF1C1B18),
                        minimumSize: const Size(64, 64),
                      ),
                      onPressed: _togglePlay,
                      icon: Icon(
                        _isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 36,
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      right: 12,
                      child: Text(
                        '${VideoLesson.formatSeconds(_positionSeconds)} / ${lesson.formattedDuration}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Thanh tua & tốc độ
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                children: [
                  Slider(
                    value: _positionSeconds.toDouble(),
                    min: 0,
                    max: lesson.durationSeconds.toDouble(),
                    onChanged: (val) => _seekTo(val.round()),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Lùi 15 giây',
                            icon: const Icon(Icons.replay_10_rounded),
                            onPressed: () => _seekTo(_positionSeconds - 15),
                          ),
                          IconButton(
                            tooltip: _isPlaying ? 'Tạm dừng' : 'Phát',
                            icon: Icon(
                              _isPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded,
                              size: 32,
                              color: palette.accent,
                            ),
                            onPressed: _togglePlay,
                          ),
                          IconButton(
                            tooltip: 'Tới 15 giây',
                            icon: const Icon(Icons.forward_10_rounded),
                            onPressed: () => _seekTo(_positionSeconds + 15),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: _cycleSpeed,
                        child: Text(
                          '${_speed}x',
                          style: TextStyle(
                            color: palette.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_restored) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Đã khôi phục vị trí xem dở tại ${VideoLesson.formatSeconds(_positionSeconds)}.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.gold,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),

          Text(lesson.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            '${lesson.speaker} · ${lesson.formattedDuration}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            lesson.description,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),

          OutlinedButton.icon(
            onPressed: _openSourceUrl,
            icon: const Icon(Icons.public_rounded, size: 18),
            label: Text('Mở video trực tiếp trên ${lesson.sourceType.label}'),
          ),
        ],
      ),
    );
  }
}
