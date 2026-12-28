import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/mock/mock_data.dart';
import '../../../data/models/book.dart';
import '../models/cross_reference.dart';

/// Popup (bottom sheet) hiển thị tham chiếu chéo sang sách khác hoặc liên kết Internet
/// mà không làm mất vị trí đang đọc.
class CrossReferenceSheet extends StatelessWidget {
  const CrossReferenceSheet({
    super.key,
    required this.reference,
    required this.onOpenBook,
  });

  final CrossReference reference;
  final void Function(Book targetBook, int chapterIndex) onOpenBook;

  Book? _findTargetBook() {
    final id = reference.targetBookId;
    if (id == null) return null;
    for (final book in MockData.books) {
      if (book.id == id) return book;
    }
    return null;
  }

  Future<void> _openSafeBrowser(BuildContext context, String urlString) async {
    final uri = Uri.tryParse(urlString);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Liên kết không hợp lệ.')),
      );
      return;
    }

    final ok = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể mở trình duyệt trong ứng dụng lúc này.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final targetBook = reference.type == CrossReferenceType.book
        ? _findTargetBook()
        : null;
    final isWeb = reference.type == CrossReferenceType.web;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: AppSpacing.pillRadius,
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: AppSpacing.pillRadius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isWeb
                            ? Icons.public_rounded
                            : Icons.auto_stories_rounded,
                        size: 14,
                        color: palette.accent,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isWeb ? 'Nguồn Internet' : 'Tham chiếu chéo',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              reference.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 2),
            Text(
              reference.sourceLabel,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(AppSpacing.radiusSm),
                ),
                border: Border(left: BorderSide(color: palette.gold, width: 3)),
              ),
              child: Text(
                reference.excerpt,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(height: 1.6),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: isWeb && reference.url != null
                  ? FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accent,
                        foregroundColor: palette.accentOnColor,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () =>
                          _openSafeBrowser(context, reference.url!),
                      icon: const Icon(Icons.open_in_browser_rounded, size: 18),
                      label: const Text('Mở trình duyệt trong app an toàn'),
                    )
                  : targetBook != null
                  ? FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accent,
                        foregroundColor: palette.accentOnColor,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        onOpenBook(targetBook, reference.targetChapterIndex);
                      },
                      icon: const Icon(Icons.menu_book_rounded, size: 18),
                      label: const Text('Mở sách đó'),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
