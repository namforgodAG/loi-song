import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../models/epub_document.dart';
import '../models/reader_settings.dart';

/// Bảng 3 tab: Mục lục, Đánh dấu trang, và Tô sáng & Ghi chú.
class ReaderTocSheet extends StatelessWidget {
  const ReaderTocSheet({
    super.key,
    required this.document,
    required this.currentChapterIndex,
    required this.bookmarks,
    required this.highlights,
    required this.onJumpToChapter,
  });

  final EpubDocument document;
  final int currentChapterIndex;
  final List<ReaderBookmark> bookmarks;
  final List<ReaderHighlight> highlights;
  final ValueChanged<int> onJumpToChapter;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return DefaultTabController(
      length: 3,
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.62,
          child: Column(
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: AppSpacing.pillRadius,
                ),
              ),
              TabBar(
                labelColor: palette.accent,
                unselectedLabelColor: palette.textSecondary,
                indicatorColor: palette.accent,
                tabs: [
                  const Tab(text: 'Mục lục'),
                  Tab(text: 'Đánh dấu (${bookmarks.length})'),
                  Tab(text: 'Ghi chú (${highlights.length})'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    // Tab 1: Mục lục nhiều cấp
                    Builder(
                      builder: (context) {
                        final entries = document.tocEntries.isNotEmpty
                            ? document.tocEntries
                            : [
                                for (var i = 0;
                                    i < document.chapters.length;
                                    i++)
                                  EpubTocEntry(
                                    title: document.chapters[i].title,
                                    chapterIndex: i,
                                    level: 0,
                                  ),
                              ];
                        return ListView.separated(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          itemCount: entries.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            final active =
                                entry.chapterIndex == currentChapterIndex &&
                                entry.level <= 1;
                            final indent = (entry.level.clamp(0, 3)) * 18.0;
                            return ListTile(
                              contentPadding: EdgeInsets.only(
                                left: 12 + indent,
                                right: 12,
                              ),
                              title: Text(
                                entry.title,
                                style: TextStyle(
                                  fontSize: entry.level == 0
                                      ? 14.5
                                      : (entry.level == 1 ? 13.5 : 13),
                                  fontWeight: entry.level == 0 || active
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: active
                                      ? palette.accent
                                      : palette.textPrimary,
                                ),
                              ),
                              trailing: active
                                  ? Icon(
                                      Icons.bookmark_rounded,
                                      size: 18,
                                      color: palette.accent,
                                    )
                                  : null,
                              onTap: () {
                                Navigator.pop(context);
                                onJumpToChapter(entry.chapterIndex);
                              },
                            );
                          },
                        );
                      },
                    ),

                    // Tab 2: Đánh dấu
                    bookmarks.isEmpty
                        ? Center(
                            child: Text(
                              'Chưa có trang nào được đánh dấu.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount: bookmarks.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final bm = bookmarks[index];
                              return ListTile(
                                leading: Icon(
                                  Icons.bookmark_rounded,
                                  color: palette.gold,
                                ),
                                title: Text(bm.chapterTitle),
                                subtitle: Text(
                                  'Chương ${bm.chapterIndex + 1}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                onTap: () {
                                  Navigator.pop(context);
                                  onJumpToChapter(bm.chapterIndex);
                                },
                              );
                            },
                          ),

                    // Tab 3: Tô sáng & Ghi chú
                    highlights.isEmpty
                        ? Center(
                            child: Text(
                              'Chạm vào bất kỳ đoạn văn nào để tô sáng & ghi chú.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount: highlights.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.xs),
                            itemBuilder: (context, index) {
                              final hl = highlights[index];
                              return InkWell(
                                borderRadius: AppSpacing.cardRadius,
                                onTap: () {
                                  Navigator.pop(context);
                                  onJumpToChapter(hl.chapterIndex);
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: hl.color.background,
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusSm,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        hl.excerpt,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodyMedium,
                                      ),
                                      if (hl.note != null &&
                                          hl.note!.trim().isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          'Ghi chú: ${hl.note}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: palette.textPrimary,
                                                fontStyle: FontStyle.italic,
                                              ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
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
