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
    this.allBooks,
  });

  final CrossReference reference;
  final void Function(Book targetBook, int chapterIndex) onOpenBook;
  final List<Book>? allBooks;

  Book? _findTargetBook() {
    final id = reference.targetBookId;
    if (id == null) return null;
    final pool = allBooks ?? MockData.books;
    for (final book in pool) {
      if (book.id == id) return book;
    }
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

/// Bottom sheet hiển thị kết quả **tham chiếu chéo tất cả sách trong thư viện**
/// kèm **liên kết tra cứu Internet** cho cụm từ người dùng vừa bôi đen.
class CrossLibraryResultsSheet extends StatelessWidget {
  const CrossLibraryResultsSheet({
    super.key,
    required this.phrase,
    required this.libraryResults,
    required this.webLinks,
    required this.allBooks,
    required this.onOpenBook,
    this.currentBookResults = const [],
    this.onJumpToCurrentChapter,
  });

  final String phrase;
  final List<CrossReference> currentBookResults;
  final List<CrossReference> libraryResults;
  final List<CrossReference> webLinks;
  final List<Book> allBooks;
  final void Function(Book targetBook, int chapterIndex) onOpenBook;
  final ValueChanged<int>? onJumpToCurrentChapter;

  Book? _findBook(String? id) {
    if (id == null) return null;
    for (final b in allBooks) {
      if (b.id == id) return b;
    }
    return null;
  }

  Future<void> _openUrl(BuildContext context, String urlString) async {
    final uri = Uri.tryParse(urlString);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) return;
    final ok = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được trình duyệt trong app.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tham chiếu chéo & Internet',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'Cụm từ: “$phrase”',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: palette.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: ListView(
                  children: [
                    if (currentBookResults.isNotEmpty) ...[
                      Text(
                        'Trong sách này (${currentBookResults.length})',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      for (final ref in currentBookResults)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: palette.background,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusSm,
                              ),
                              border: Border.all(
                                color: palette.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ref.title,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  ref.sourceLabel,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  ref.excerpt,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: palette.textPrimary,
                                        height: 1.5,
                                      ),
                                ),
                                if (onJumpToCurrentChapter != null) ...[
                                  const SizedBox(height: 4),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      onPressed: () {
                                        Navigator.pop(context);
                                        onJumpToCurrentChapter!(
                                          ref.targetChapterIndex,
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Đến chương đó'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    Text(
                      'Các sách khác trong thư viện (${libraryResults.length})',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (libraryResults.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.background,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                          border: Border.all(color: palette.border),
                        ),
                        child: Text(
                          'Chưa thấy đoạn trùng khớp ở sách khác trong thư viện. Bạn có thể tra cứu trực tiếp trên Internet bên dưới.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      )
                    else
                      for (final ref in libraryResults)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: palette.background,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusSm,
                              ),
                              border: Border.all(color: palette.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ref.title,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  ref.sourceLabel,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  ref.excerpt,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: palette.textPrimary,
                                        height: 1.5,
                                      ),
                                ),
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () {
                                      final book = _findBook(ref.targetBookId);
                                      if (book == null) return;
                                      Navigator.pop(context);
                                      onOpenBook(book, ref.targetChapterIndex);
                                    },
                                    icon: const Icon(
                                      Icons.menu_book_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Mở sách đó'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Nguồn trên Internet',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    for (final web in webLinks)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            side: BorderSide(color: palette.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusSm,
                              ),
                            ),
                          ),
                          onPressed: web.url == null
                              ? null
                              : () => _openUrl(context, web.url!),
                          icon: Icon(
                            Icons.public_rounded,
                            size: 18,
                            color: palette.accent,
                          ),
                          label: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                web.title,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                web.sourceLabel,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
