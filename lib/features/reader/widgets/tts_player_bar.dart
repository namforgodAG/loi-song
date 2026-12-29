import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../services/tts/tts_controller.dart';
import '../services/tts/tts_engine.dart';

/// Thanh điều khiển nghe sách tiếng Việt nổi gọn gàng phía trên thanh tiến độ.
class TtsPlayerBar extends StatelessWidget {
  const TtsPlayerBar({
    super.key,
    required this.controller,
    this.voiceLabel,
    this.onVoiceTap,
    this.onBookmarkTap,
  });

  final TtsController controller;

  /// Nhãn giọng đang dùng (vd: "Thục Đoan · Miền Nam").
  final String? voiceLabel;

  /// Bấm để mở bảng chọn giọng đọc ngay trên thanh nghe.
  final VoidCallback? onVoiceTap;

  /// Bấm để lưu khoảnh khắc đang nghe (Audio Bookmark kiểu Lazibook).
  final VoidCallback? onBookmarkTap;

  void _showSleepTimerSheet(BuildContext context) {
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hẹn giờ tắt âm thanh',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final mode in SleepTimerMode.values)
                ListTile(
                  title: Text(mode.label),
                  trailing: controller.sleepTimerMode == mode
                      ? Icon(Icons.check_rounded, color: palette.accent)
                      : null,
                  onTap: () {
                    controller.setSleepTimer(mode);
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final speedLabel = controller.speed == controller.speed.roundToDouble()
        ? '${controller.speed.toStringAsFixed(1)}x'
        : '${controller.speed}x';

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final currentNum = controller.currentIndex >= 0
            ? controller.currentIndex + 1
            : 1;
        return Container(
          margin: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: palette.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Đoạn trước',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.skip_previous_rounded, size: 22),
                    onPressed: controller.previousParagraph,
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.accentOnColor,
                      shape: const CircleBorder(),
                      minimumSize: const Size(38, 38),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => controller.isPlaying
                        ? controller.pause()
                        : controller.openAndTogglePlay(),
                    child: Icon(
                      controller.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 22,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đoạn tiếp',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.skip_next_rounded, size: 22),
                    onPressed: controller.nextParagraph,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: onVoiceTap,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Đoạn $currentNum/${controller.totalBlocks}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                          Row(
                            children: [
                              Icon(Icons.record_voice_over_rounded,
                                  size: 13, color: palette.accent),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  voiceLabel ?? '${controller.voiceName} · Miền Nam',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: palette.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (onVoiceTap != null)
                                Icon(Icons.arrow_drop_down_rounded,
                                    size: 18, color: palette.accent),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: controller.cycleSpeed,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    child: Text(
                      speedLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    ),
                  ),
                  if (onBookmarkTap != null)
                    IconButton(
                      tooltip: 'Lưu khoảnh khắc nghe',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.bookmark_add_outlined,
                        size: 19,
                        color: palette.gold,
                      ),
                      onPressed: onBookmarkTap,
                    ),
                  IconButton(
                    tooltip: 'Hẹn giờ tắt',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.timer_outlined,
                      size: 19,
                      color: controller.sleepTimerMode == SleepTimerMode.off
                          ? palette.textSecondary
                          : palette.gold,
                    ),
                    onPressed: () => _showSleepTimerSheet(context),
                  ),
                  IconButton(
                    tooltip: 'Đóng trình nghe',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: controller.stopAndHide,
                  ),
                ],
              ),
              if (controller.sleepTimerMode != SleepTimerMode.off)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Hẹn giờ tắt: ${controller.sleepTimerBadge}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.gold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
