import 'package:flutter/material.dart';

import '../../data/models/book.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Bìa sách tinh tế với màu gradient và kiểu chữ serif.
/// Sau này khi có ảnh bìa thật, chỉ cần thay thế phần nền bằng Image.network.
class BookCoverArt extends StatelessWidget {
  const BookCoverArt({
    super.key,
    required this.book,
    this.width,
    this.height = 148,
    this.compact = false,
  });

  final Book book;
  final double? width;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: EdgeInsets.all(compact ? 10 : 14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            compact ? 'EPUB' : book.category.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: compact ? 9.5 : 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
            ),
          ),
          Text(
            book.title,
            maxLines: compact ? 3 : 4,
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
