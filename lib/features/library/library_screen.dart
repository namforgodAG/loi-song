import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/book_cover_card.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/book.dart';
import '../../data/state/community_store.dart';
import '../../data/state/library_store.dart';
import '../offline/offline_library_service.dart';
import '../reader/reader_screen.dart';
import '../reader/services/tts/global_audio_store.dart';
import '../reader/services/tts/tts_settings_store.dart';
import '../video/models/video_lesson.dart';
import '../video/video_player_screen.dart';
import 'models/library_display_settings.dart';
import 'widgets/import_book_sheet.dart';
import 'widgets/library_appearance_sheet.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.communityStore,
    required this.libraryStore,
    required this.offlineService,
    required this.ttsSettingsStore,
    required this.onQuoteSentToGroup,
    this.globalAudioStore,
  });

  final ReadingThemeMode currentThemeMode;
  final ValueChanged<ReadingThemeMode> onThemeModeChanged;
  final CommunityStore communityStore;
  final LibraryStore libraryStore;
  final OfflineLibraryService offlineService;
  final TtsSettingsStore ttsSettingsStore;
  final VoidCallback onQuoteSentToGroup;
  final GlobalAudioStore? globalAudioStore;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _selectedCategory = MockData.bookCategories.first;
  final LibraryDisplayStore _displayStore = LibraryDisplayStore();

  @override
  void initState() {
    super.initState();
    _displayStore.initialize();
  }

  @override
  void dispose() {
    _displayStore.dispose();
    super.dispose();
  }

  Future<void> _openAppearanceSheet() async {
    final palette = context.palette;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (_) => LibraryAppearanceSheet(
        displayStore: _displayStore,
        currentThemeMode: widget.currentThemeMode,
        onThemeModeChanged: widget.onThemeModeChanged,
      ),
    );
  }

  List<Book> _sortBooks(List<Book> input, LibrarySortMode sortBy) {
    final copy = List<Book>.of(input);
    switch (sortBy) {
      case LibrarySortMode.newest:
        return copy;
      case LibrarySortMode.progress:
        copy.sort((a, b) => b.progress.compareTo(a.progress));
        return copy;
      case LibrarySortMode.title:
        copy.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        return copy;
      case LibrarySortMode.author:
        copy.sort((a, b) => a.author.toLowerCase().compareTo(b.author.toLowerCase()));
        return copy;
    }
  }

  Future<void> _openImportSheet() async {
    final palette = context.palette;
    final addedTitle = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (_) => ImportBookSheet(libraryStore: widget.libraryStore),
    );
    if (addedTitle != null && mounted) {
      setState(() => _selectedCategory = MockData.bookCategories.first);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã nhập sách “$addedTitle” vào thư viện.')),
      );
    }
  }

  void _openBookActionsSheet(Book book) {
    final palette = context.palette;
    final isDownloaded = widget.offlineService.isDownloaded(book.id);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                book.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                book.author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  isDownloaded
                      ? Icons.offline_pin_outlined
                      : Icons.download_for_offline_outlined,
                  color: palette.accent,
                ),
                title: Text(
                  isDownloaded ? 'Gỡ bản tải offline' : 'Tải về đọc offline',
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  widget.offlineService.toggleDownload(book.id);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  'Xoá / gỡ khỏi thư viện',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _confirmRemoveBook(book);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmRemoveBook(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Xoá / gỡ sách?'),
        content: Text(
          'Bạn có chắc muốn gỡ “${book.title}” khỏi thư viện không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Xoá sách'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await widget.offlineService.removeDownload(book.id);
      widget.libraryStore.removeBook(book.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã gỡ “${book.title}” khỏi thư viện.')),
        );
      }
    }
  }

  void _openQuickPreview(Book book) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          book: book,
          currentThemeMode: widget.currentThemeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          communityStore: widget.communityStore,
          libraryStore: widget.libraryStore,
          voiceName: widget.ttsSettingsStore.voiceId,
          ttsEngine: widget.globalAudioStore == null
              ? widget.ttsSettingsStore.buildEngine(bookId: book.id)
              : null,
          ttsSettingsStore: widget.ttsSettingsStore,
          globalAudioStore: widget.globalAudioStore,
          onQuoteSentToGroup: widget.onQuoteSentToGroup,
        ),
      ),
    );
    return;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: Listenable.merge([widget.libraryStore, _displayStore]),
      builder: (context, _) {
        final display = _displayStore.settings;
        final allBooks = widget.libraryStore.books;
        final featured = allBooks.isNotEmpty ? allBooks.first : null;
        final filtered = _sortBooks(
          widget.libraryStore.filterByCategory(_selectedCategory),
          display.sortBy,
        );

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.md,
              AppSpacing.screenPadding,
              AppSpacing.xxl,
            ),
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/thien_thu_logo.png',
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Thiên Thư',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Thư viện',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _openImportSheet,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.accentOnColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppSpacing.pillRadius,
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text(
                      'Nhập sách',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: palette.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.border),
                    ),
                    child: IconButton(
                      onPressed: _openAppearanceSheet,
                      tooltip: 'Tinh chỉnh giao diện',
                      icon: Icon(
                        Icons.tune_rounded,
                        color: palette.accent,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Sách đang đọc nổi bật
              if (display.showCurrentlyReading && featured != null) ...[
                _CurrentlyReadingCard(
                  book: featured,
                  showFormatBadge: display.showFormatBadge,
                  showProgressBar: display.showProgressBar,
                  onTap: () => _openQuickPreview(featured),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Bộ lọc chủ đề
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: MockData.bookCategories.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final category = MockData.bookCategories[index];
                    final isSelected = category == _selectedCategory;
                    return ChoiceChip(
                      label: Text(category),
                      selected: isSelected,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = category),
                      showCheckmark: false,
                      backgroundColor: palette.surface,
                      selectedColor: palette.accent,
                      side: BorderSide(
                        color: isSelected ? palette.accent : palette.border,
                      ),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppSpacing.pillRadius,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: isSelected
                            ? palette.accentOnColor
                            : palette.textSecondary,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Danh sách sách (${filtered.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _openAppearanceSheet,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: Icon(
                      Icons.palette_outlined,
                      size: 16,
                      color: palette.accent,
                    ),
                    label: Text(
                      'Giao diện',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              if (filtered.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      children: [
                        Text(
                          'Chưa có sách nào trong mục này.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: _openImportSheet,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Nhập sách mới'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (display.viewMode == LibraryViewMode.list)
                Column(
                  children: filtered.map((book) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ListenableBuilder(
                        listenable: widget.offlineService,
                        builder: (context, _) => _BookListItem(
                          book: book,
                          showFormatBadge: display.showFormatBadge,
                          showProgressBar: display.showProgressBar,
                          isDownloaded: widget.offlineService.isDownloaded(
                            book.id,
                          ),
                          isDownloading: widget.offlineService.isDownloading(
                            book.id,
                          ),
                          onToggleDownload: () =>
                              widget.offlineService.toggleDownload(book.id),
                          onMoreTap: () => _openBookActionsSheet(book),
                          onTap: () => _openQuickPreview(book),
                        ),
                      ),
                    );
                  }).toList(),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount:
                        display.viewMode == LibraryViewMode.grid3 ? 3 : 2,
                    crossAxisSpacing:
                        display.viewMode == LibraryViewMode.grid3 ? 10 : 14,
                    mainAxisSpacing:
                        display.viewMode == LibraryViewMode.grid3 ? 10 : 14,
                    childAspectRatio: display.viewMode == LibraryViewMode.grid3
                        ? (display.coverScale.childAspectRatio - 0.08)
                        : display.coverScale.childAspectRatio,
                  ),
                  itemBuilder: (context, index) {
                    final book = filtered[index];
                    return ListenableBuilder(
                      listenable: widget.offlineService,
                      builder: (context, _) => _BookGridItem(
                        book: book,
                        compact: display.viewMode == LibraryViewMode.grid3,
                        showFormatBadge: display.showFormatBadge,
                        showProgressBar: display.showProgressBar,
                        isDownloaded: widget.offlineService.isDownloaded(
                          book.id,
                        ),
                        isDownloading: widget.offlineService.isDownloading(
                          book.id,
                        ),
                        onToggleDownload: () =>
                            widget.offlineService.toggleDownload(book.id),
                        onMoreTap: () => _openBookActionsSheet(book),
                        onTap: () => _openQuickPreview(book),
                      ),
                    );
                  },
                ),

              if (display.showVideoSection) ...[
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Video bài học',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: VideoLessonsData.lessons.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final lesson = VideoLessonsData.lessons[index];
                    return SizedBox(
                      width: 248,
                      child: Card(
                        child: InkWell(
                          borderRadius: AppSpacing.cardRadius,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => VideoPlayerScreen(lesson: lesson),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.play_circle_filled_rounded,
                                      color: palette.accent,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${lesson.sourceType.label} · ${lesson.formattedDuration}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: palette.accent,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  lesson.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  lesson.speaker,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _CurrentlyReadingCard extends StatelessWidget {
  const _CurrentlyReadingCard({
    required this.book,
    required this.showFormatBadge,
    required this.showProgressBar,
    required this.onTap,
  });

  final Book book;
  final bool showFormatBadge;
  final bool showProgressBar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final percent = (book.progress * 100).round();

    return Card(
      child: InkWell(
        borderRadius: AppSpacing.cardRadius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Row(
            children: [
              _MiniCover(book: book, showFormatBadge: showFormatBadge),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ĐANG ĐỌC TIẾP',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.gold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (showProgressBar) ...[
                      const SizedBox(height: AppSpacing.sm),
                      ClipRRect(
                        borderRadius: AppSpacing.pillRadius,
                        child: LinearProgressIndicator(
                          value: book.progress,
                          minHeight: 5,
                          backgroundColor: palette.border,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            palette.accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Chương ${book.currentChapter}/${book.totalChapters}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            '$percent%',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ],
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

class _MiniCover extends StatelessWidget {
  const _MiniCover({required this.book, this.showFormatBadge = true});

  final Book book;
  final bool showFormatBadge;

  @override
  Widget build(BuildContext context) {
    return BookCoverArt(
      book: book,
      width: 72,
      height: 108,
      compact: true,
      showFormatBadge: showFormatBadge,
    );
  }
}

class _BookGridItem extends StatelessWidget {
  const _BookGridItem({
    required this.book,
    required this.isDownloaded,
    required this.isDownloading,
    required this.onToggleDownload,
    required this.onMoreTap,
    required this.onTap,
    this.compact = false,
    this.showFormatBadge = true,
    this.showProgressBar = true,
  });

  final Book book;
  final bool isDownloaded;
  final bool isDownloading;
  final VoidCallback onToggleDownload;
  final VoidCallback onMoreTap;
  final VoidCallback onTap;
  final bool compact;
  final bool showFormatBadge;
  final bool showProgressBar;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Card(
      child: InkWell(
        borderRadius: AppSpacing.cardRadius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(compact ? 6 : 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: BookCoverArt(
                  book: book,
                  width: double.infinity,
                  height: double.infinity,
                  compact: compact,
                  showFormatBadge: showFormatBadge,
                ),
              ),
              SizedBox(height: compact ? 6 : 8),
              if (showProgressBar && book.progress > 0) ...[
                ClipRRect(
                  borderRadius: AppSpacing.pillRadius,
                  child: LinearProgressIndicator(
                    value: book.progress.clamp(0.0, 1.0),
                    minHeight: 3,
                    backgroundColor: palette.border,
                    valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                  ),
                ),
                const SizedBox(height: 5),
              ],
              Text(
                book.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: compact ? 11.5 : 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!compact) ...[
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        book.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    InkWell(
                      borderRadius: AppSpacing.pillRadius,
                      onTap: onToggleDownload,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: isDownloading
                            ? SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: palette.accent,
                                ),
                              )
                            : Icon(
                                isDownloaded
                                    ? Icons.offline_pin_rounded
                                    : Icons.download_for_offline_outlined,
                                size: 18,
                                color: isDownloaded
                                    ? palette.accent
                                    : palette.textSecondary,
                              ),
                      ),
                    ),
                    InkWell(
                      borderRadius: AppSpacing.pillRadius,
                      onTap: onMoreTap,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.more_vert_rounded,
                          size: 17,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BookListItem extends StatelessWidget {
  const _BookListItem({
    required this.book,
    required this.showFormatBadge,
    required this.showProgressBar,
    required this.isDownloaded,
    required this.isDownloading,
    required this.onToggleDownload,
    required this.onMoreTap,
    required this.onTap,
  });

  final Book book;
  final bool showFormatBadge;
  final bool showProgressBar;
  final bool isDownloaded;
  final bool isDownloading;
  final VoidCallback onToggleDownload;
  final VoidCallback onMoreTap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final percent = (book.progress * 100).round();
    return Card(
      child: InkWell(
        borderRadius: AppSpacing.cardRadius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              BookCoverArt(
                book: book,
                width: 54,
                height: 78,
                compact: true,
                showFormatBadge: showFormatBadge,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${book.author} · ${book.category}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (showProgressBar) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: AppSpacing.pillRadius,
                              child: LinearProgressIndicator(
                                value: book.progress.clamp(0.0, 1.0),
                                minHeight: 4,
                                backgroundColor: palette.border,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  palette.accent,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$percent%',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onToggleDownload,
                icon: isDownloading
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.accent,
                        ),
                      )
                    : Icon(
                        isDownloaded
                            ? Icons.offline_pin_rounded
                            : Icons.download_for_offline_outlined,
                        color: isDownloaded
                            ? palette.accent
                            : palette.textSecondary,
                      ),
              ),
              IconButton(
                onPressed: onMoreTap,
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
