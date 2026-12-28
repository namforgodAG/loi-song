import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/mock/mock_data.dart';
import '../../../data/state/library_store.dart';
import '../services/book_importer.dart';

/// Bảng nhập sách đa nguồn & đa định dạng:
/// 1. Chọn file từ Thiết bị / Google Drive / iCloud (.epub, .txt, .md, .docx, .html, .pdf)
/// 2. Tải trực tiếp từ liên kết URL (https://...)
/// 3. Nhập tay / dán nội dung văn bản
class ImportBookSheet extends StatefulWidget {
  const ImportBookSheet({super.key, required this.libraryStore});

  final LibraryStore libraryStore;

  @override
  State<ImportBookSheet> createState() => _ImportBookSheetState();
}

class _ImportBookSheetState extends State<ImportBookSheet> {
  final _titleController = TextEditingController();
  final _authorController = TextEditingController();
  final _contentController = TextEditingController();
  final _urlController = TextEditingController();

  late String _selectedCategory;
  bool _isBusy = false;
  String? _errorText;

  List<String> get _categories =>
      MockData.bookCategories.where((c) => c != 'Tất cả').toList();

  @override
  void initState() {
    super.initState();
    _selectedCategory = _categories.first;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    _contentController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _pickFileFromDevice() async {
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: BookImporter.supportedExtensions,
      );
      if (file == null) {
        if (mounted) setState(() => _isBusy = false);
        return;
      }

      final bytes = await file.readAsBytes();

      final book = BookImporter.importFromBytes(
        bytes: bytes,
        fileName: file.name,
        category: _selectedCategory,
        source: BookImportSource.device,
        overrideTitle: _titleController.text,
        overrideAuthor: _authorController.text,
      );
      widget.libraryStore.addBook(book);
      if (mounted) Navigator.pop(context, book.title);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.toString().replaceFirst('FormatException: ', '');
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _importFromUrl() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      setState(() => _errorText = 'Vui lòng dán liên kết URL của tệp sách.');
      return;
    }

    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    try {
      final book = await BookImporter.importFromUrl(
        url: url,
        category: _selectedCategory,
        overrideTitle: _titleController.text,
        overrideAuthor: _authorController.text,
      );
      widget.libraryStore.addBook(book);
      if (mounted) Navigator.pop(context, book.title);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.toString().replaceFirst('FormatException: ', '');
          _isBusy = false;
        });
      }
    }
  }

  void _submitManual() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _errorText = 'Vui lòng nhập tên sách.');
      return;
    }
    final book = widget.libraryStore.importBook(
      title: title,
      author: _authorController.text,
      category: _selectedCategory,
      contentText: _contentController.text,
    );
    Navigator.pop(context, book.title);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return DefaultTabController(
      length: 3,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
          ),
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.68,
            child: Column(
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
                Text(
                  'Nhập sách đa nguồn',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Hỗ trợ EPUB, TXT, Markdown, DOCX, HTML và PDF.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                TabBar(
                  labelColor: palette.accent,
                  unselectedLabelColor: palette.textSecondary,
                  indicatorColor: palette.accent,
                  tabs: const [
                    Tab(text: 'Chọn file'),
                    Tab(text: 'Từ URL'),
                    Tab(text: 'Nhập tay'),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  decoration: InputDecoration(
                    labelText: 'Lưu vào chủ đề',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                  items: _categories
                      .map(
                        (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedCategory = value);
                    }
                  },
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _errorText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: TabBarView(
                    children: [
                      // Tab 1: Chọn file từ Thiết bị / Drive / iCloud
                      SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              decoration: BoxDecoration(
                                color: palette.background,
                                borderRadius: AppSpacing.cardRadius,
                                border: Border.all(color: palette.border),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.upload_file_rounded,
                                    size: 36,
                                    color: palette.accent,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Chọn tệp từ điện thoại, Google Drive hoặc iCloud',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    alignment: WrapAlignment.center,
                                    children: BookFileFormat.values
                                        .map(
                                          (f) => Chip(
                                            label: Text(
                                              '.${f.extensions.first}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                              ),
                                            ),
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                        )
                                        .toList(),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: palette.accent,
                                      foregroundColor: palette.accentOnColor,
                                    ),
                                    onPressed: _isBusy
                                        ? null
                                        : _pickFileFromDevice,
                                    icon: _isBusy
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.folder_open_rounded,
                                            size: 18,
                                          ),
                                    label: Text(
                                      _isBusy
                                          ? 'Đang xử lý...'
                                          : 'Chọn tệp sách',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Tab 2: Nhập từ liên kết URL
                      SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _urlController,
                              keyboardType: TextInputType.url,
                              decoration: InputDecoration(
                                labelText: 'Đường dẫn tệp sách (HTTPS)',
                                hintText: 'https://example.com/sach.epub',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusSm,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _titleController,
                              decoration: InputDecoration(
                                labelText: 'Tên sách (không bắt buộc)',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusSm,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Mẹo: Hỗ trợ liên kết tải trực tiếp từ website, GitHub Raw, Dropbox hoặc máy chủ hội thánh.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accent,
                                foregroundColor: palette.accentOnColor,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                              ),
                              onPressed: _isBusy ? null : _importFromUrl,
                              icon: const Icon(
                                Icons.cloud_download_outlined,
                                size: 18,
                              ),
                              label: Text(
                                _isBusy ? 'Đang tải...' : 'Tải & nhập sách',
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Tab 3: Nhập tay / Dán chữ
                      SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _titleController,
                              decoration: InputDecoration(
                                labelText: 'Tên sách *',
                                hintText: 'Ví dụ: Ánh Sáng Trong Đêm',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusSm,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _authorController,
                              decoration: InputDecoration(
                                labelText: 'Tác giả',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusSm,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _contentController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                labelText: 'Nội dung khởi đầu',
                                hintText: 'Dán văn bản tiếng Việt...',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusSm,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accent,
                                foregroundColor: palette.accentOnColor,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                              ),
                              onPressed: _submitManual,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Thêm vào thư viện'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
