import 'package:flutter/material.dart';

import '../../data/models/book.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Bìa sách tinh tế: hiển thị ảnh bìa thật (EPUB/tự chọn) nếu có,
/// hoặc dùng bìa chữ serif nền gradient khi sách chưa có ảnh bìa.
class BookCoverArt extends StatelessWidget {
  const BookCoverArt({
    super.key,
    required this.book,
    this.width,
    this.height = 148,
    this.compact = false,
    this.showFormatBadge = true,
  });

  final Book book;
  final double? width;
  final double height;
  final bool compact;
  final bool showFormatBadge;

  @override
  Widget build(BuildContext context) {
    final fallback = _GradientCoverContent(
      book: book,
      compact: compact,
      showFormatBadge: showFormatBadge,
    );

    final coverBytes = book.coverImageBytes;
    final hasImage = coverBytes != null && coverBytes.isNotEmpty;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: AppSpacing.coverRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [book.coverStartColor, book.coverEndColor],
        ),
        boxShadow: [
          BoxShadow(
            color: book.coverEndColor.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: AppSpacing.coverRadius,
        child: hasImage
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(
                    coverBytes,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => fallback,
                  ),
                  if (showFormatBadge)
                    Positioned(
                      top: compact ? 6 : 8,
                      left: compact ? 6 : 8,
                      child: _CoverBadge(
                        label: book.formatLabel,
                        fontSize: compact ? 8.5 : 9.5,
                      ),
                    ),
                  if (book.hasAudio && !compact)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.48),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.headphones_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              )
            : fallback,
      ),
    );
  }
}

class _GradientCoverContent extends StatelessWidget {
  const _GradientCoverContent({
    required this.book,
    required this.compact,
    required this.showFormatBadge,
  });

  final Book book;
  final bool compact;
  final bool showFormatBadge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(compact ? 10 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  compact ? book.formatLabel : book.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: compact ? 9.5 : 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: compact ? 0.6 : 0.1,
                  ),
                ),
              ),
              if (!compact && book.hasAudio) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.headphones_rounded,
                  size: 14,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ],
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!compact && showFormatBadge) ...[
                _CoverBadge(label: book.formatLabel, fontSize: 9.0),
                const SizedBox(height: 6),
              ],
              Text(
                book.title,
                maxLines: compact ? 3 : 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTypography.readingFontFamily,
                  color: Colors.white,
                  fontSize: compact ? 11.5 : 14,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CoverBadge extends StatelessWidget {
  const _CoverBadge({required this.label, required this.fontSize});

  final String label;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

/// Thẻ hiển thị tiến độ đọc sách gọn gàng.
class ReadingProgressBar extends StatelessWidget {
  const ReadingProgressBar({super.key, required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ClipRRect(
      borderRadius: AppSpacing.pillRadius,
      child: LinearProgressIndicator(
        value: progress.clamp(0, 1),
        minHeight: 5,
        backgroundColor: palette.border,
        valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
      ),
    );
  }
}
