import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../services/tts/global_audio_store.dart';

/// Thanh **Mini-Player nổi kiểu Lazibook** nằm ngay trên thanh điều hướng dưới cùng
/// khi người dùng rời màn hình đọc sách để lướt Thư viện, Cộng đồng, Nhóm nhỏ...
class GlobalMiniPlayer extends StatelessWidget {
  const GlobalMiniPlayer({
    super.key,
    required this.store,
    required this.onOpenReader,
  });

  final GlobalAudioStore store;
  final VoidCallback onOpenReader;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        if (!store.hasActiveSession) return const SizedBox.shrink();
        final book = store.activeBook!;
        final ctrl = store.controller!;
        final progress = ctrl.totalBlocks <= 0
            ? 0.0
            : ((ctrl.currentIndex + 1) / ctrl.totalBlocks).clamp(0.0, 1.0);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onOpenReader,
            child: Container(
              margin: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                8,
              ),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: palette.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 44,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                book.coverStartColor,
                                book.coverEndColor,
                              ],
                            ),
                          ),
                          child: book.coverImageBytes != null
                              ? Image.memory(
                                  book.coverImageBytes!,
                                  fit: BoxFit.cover,
                                )
                              : const Icon(
                                  Icons.headphones_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                ctrl.chapterTitle.isNotEmpty
                                    ? ctrl.chapterTitle
                                    : book.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: palette.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              Text(
                                ctrl.activeBlockText.isNotEmpty
                                    ? ctrl.activeBlockText
                                    : '${book.title} · ${ctrl.voiceName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: palette.textSecondary,
                                      fontSize: 11.5,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: ctrl.isPlaying ? 'Tạm dừng' : 'Phát tiếp',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => ctrl.isPlaying
                              ? ctrl.pause()
                              : ctrl.openAndTogglePlay(),
                          icon: CircleAvatar(
                            radius: 16,
                            backgroundColor: palette.accent,
                            child: Icon(
                              ctrl.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 19,
                              color: palette.accentOnColor,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Đoạn tiếp',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.skip_next_rounded,
                            size: 20,
                            color: palette.textPrimary,
                          ),
                          onPressed: ctrl.nextParagraph,
                        ),
                        IconButton(
                          tooltip: 'Đóng trình nghe',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: palette.textSecondary,
                          ),
                          onPressed: store.stopSession,
                        ),
                      ],
                    ),
                  ),
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(AppSpacing.radiusMd),
                    ),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 2.5,
                      backgroundColor: palette.border,
                      valueColor: AlwaysStoppedAnimation(palette.accent),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
