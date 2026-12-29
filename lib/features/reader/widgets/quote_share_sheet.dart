import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/state/community_store.dart';

enum _QuoteCardStyle {
  ivory('Giấy ngà', Color(0xFFFAF6EE), Color(0xFF1A1611), Color(0xFF9E7127), Color(0xFFDCD3C2)),
  sepia('Sepia ấm', Color(0xFFF1E5CA), Color(0xFF2B1F11), Color(0xFF8B5E1A), Color(0xFFD2C09C)),
  navy('Thiên Thư', Color(0xFF1D3B4F), Color(0xFFFAF9F5), Color(0xFFE0B053), Color(0xFF335972));

  const _QuoteCardStyle(
    this.label,
    this.bg,
    this.fg,
    this.accent,
    this.border,
  );
  final String label;
  final Color bg;
  final Color fg;
  final Color accent;
  final Color border;
}

/// Tạo **Markdown chuẩn Obsidian** (YAML frontmatter + callout `> [!quote]` + ghi chú + nguồn).
String buildObsidianQuoteMarkdown({
  required String quote,
  required String bookTitle,
  required String author,
  required String chapterTitle,
  String note = '',
  DateTime? now,
}) {
  final dt = now ?? DateTime.now();
  final dateStr =
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  final cleanQuote = quote.trim().replaceAll('\n', '\n> ');
  final safeTitle = bookTitle.replaceAll('"', r'\"');
  final safeAuthor = author.replaceAll('"', r'\"');
  final safeChapter = chapterTitle.replaceAll('"', r'\"');

  final buf = StringBuffer()
    ..writeln('---')
    ..writeln('source: "$safeTitle"')
    ..writeln('author: "$safeAuthor"')
    ..writeln('chapter: "$safeChapter"')
    ..writeln('date: $dateStr')
    ..writeln('tags: [thien-thu, trich-dan]')
    ..writeln('---')
    ..writeln()
    ..writeln('> [!quote] $bookTitle — $chapterTitle')
    ..writeln('> $cleanQuote')
    ..writeln('>')
    ..writeln('> — *$author*');

  if (note.trim().isNotEmpty) {
    buf
      ..writeln()
      ..writeln('### Suy ngẫm')
      ..writeln(note.trim());
  }
  return buf.toString();
}

/// Tạo nội dung văn bản đẹp gọn để đăng **mạng xã hội** (Facebook / Zalo / Threads / Instagram).
String buildSocialQuoteText({
  required String quote,
  required String bookTitle,
  required String author,
  required String chapterTitle,
  String note = '',
}) {
  final buf = StringBuffer()
    ..writeln('“${quote.trim()}”')
    ..writeln()
    ..write('— $bookTitle');
  if (chapterTitle.trim().isNotEmpty) {
    buf.write(' · ${chapterTitle.trim()}');
  }
  if (author.trim().isNotEmpty) {
    buf.write(' ($author)');
  }
  if (note.trim().isNotEmpty) {
    buf
      ..writeln()
      ..writeln()
      ..write(note.trim());
  }
  buf
    ..writeln()
    ..writeln()
    ..write('#ThienThu #TrichDan');
  return buf.toString();
}

/// Cửa sổ **Tạo trích dẫn** khi người dùng chọn 1 câu/cụm từ tâm đắc:
/// 1. **Gửi qua Nhóm nhỏ** thảo luận trực tiếp.
/// 2. **Chia sẻ Mạng xã hội** (sao chép chữ đẹp + lưu ảnh thẻ PNG nét cao).
/// 3. **Đưa vào Obsidian** (sao chép Markdown chuẩn callout + mở thẳng app Obsidian).
class QuoteShareSheet extends StatefulWidget {
  const QuoteShareSheet({
    super.key,
    required this.quote,
    required this.bookTitle,
    required this.author,
    required this.chapterTitle,
    this.fontFamily = 'Lora',
    this.communityStore,
    this.onQuoteSentToGroup,
  });

  final String quote;
  final String bookTitle;
  final String author;
  final String chapterTitle;
  final String fontFamily;
  final CommunityStore? communityStore;
  final VoidCallback? onQuoteSentToGroup;

  @override
  State<QuoteShareSheet> createState() => _QuoteShareSheetState();
}

class _QuoteShareSheetState extends State<QuoteShareSheet> {
  final GlobalKey _cardKey = GlobalKey();
  late final TextEditingController _noteController;
  _QuoteCardStyle _style = _QuoteCardStyle.navy;
  String? _selectedGroupId;
  bool _savingImage = false;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController();
    final store = widget.communityStore;
    if (store != null && store.visibleGroups.isNotEmpty) {
      _selectedGroupId = store.selectedGroupId;
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _sendToGroup() {
    final store = widget.communityStore;
    if (store == null || store.visibleGroups.isEmpty) {
      _toast('Hiện chưa có nhóm nhỏ nào để gửi trích dẫn.');
      return;
    }
    final groupId = _selectedGroupId ?? store.visibleGroups.first.id;
    store.selectGroup(groupId);
    store.addDiscussion(
      groupId: groupId,
      content: _noteController.text.trim().isEmpty
          ? 'Câu tâm đắc mình muốn cùng cả nhóm suy ngẫm.'
          : _noteController.text.trim(),
      bookExcerpt: widget.quote.trim(),
      bookSourceLabel: '${widget.bookTitle} · ${widget.chapterTitle}',
    );
    Navigator.pop(context);
    widget.onQuoteSentToGroup?.call();
    _toast('Đã gửi trích dẫn sang phòng thảo luận nhóm!');
  }

  Future<void> _copySocialText() async {
    final caption = buildSocialQuoteText(
      quote: widget.quote,
      bookTitle: widget.bookTitle,
      author: widget.author,
      chapterTitle: widget.chapterTitle,
      note: _noteController.text,
    );
    await Clipboard.setData(ClipboardData(text: caption));
    _toast('Đã sao chép trích dẫn — dán lên Facebook/Zalo ngay!');
  }

  Future<void> _saveQuoteCardPng() async {
    if (_savingImage) return;
    setState(() => _savingImage = true);
    try {
      final ctx = _cardKey.currentContext;
      final boundary =
          ctx?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        _toast('Không chụp được thẻ trích dẫn.');
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        _toast('Không xuất được ảnh PNG.');
        return;
      }
      final bytes = byteData.buffer.asUint8List();
      final slug = widget.bookTitle
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final fileName =
          'trich_dan_${slug.isEmpty ? 'thien_thu' : slug}_${DateTime.now().millisecondsSinceEpoch}.png';

      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Lưu ảnh thẻ trích dẫn',
        fileName: fileName,
        bytes: bytes,
      );
      if (savedPath != null || mounted) {
        _toast(
          savedPath != null
              ? 'Đã lưu ảnh thẻ trích dẫn để đăng mạng xã hội!'
              : 'Đã huỷ lưu ảnh.',
        );
      }
    } catch (_) {
      await _copySocialText();
    } finally {
      if (mounted) setState(() => _savingImage = false);
    }
  }

  Future<void> _copyObsidianMarkdown() async {
    final md = buildObsidianQuoteMarkdown(
      quote: widget.quote,
      bookTitle: widget.bookTitle,
      author: widget.author,
      chapterTitle: widget.chapterTitle,
      note: _noteController.text,
    );
    await Clipboard.setData(ClipboardData(text: md));
    _toast('Đã sao chép Markdown chuẩn Obsidian (dán vào ghi chú ngay)!');
  }

  Future<void> _openInObsidian() async {
    final md = buildObsidianQuoteMarkdown(
      quote: widget.quote,
      bookTitle: widget.bookTitle,
      author: widget.author,
      chapterTitle: widget.chapterTitle,
      note: _noteController.text,
    );
    final noteName =
        'Trích dẫn - ${widget.bookTitle} (${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')})';
    final uri = Uri(
      scheme: 'obsidian',
      host: 'new',
      queryParameters: {'name': noteName, 'content': md},
    );
    await Clipboard.setData(ClipboardData(text: md));
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        _toast('Chưa mở được Obsidian — đã sao chép sẵn Markdown vào bộ nhớ tạm.');
      }
    } catch (_) {
      _toast('Chưa thấy app Obsidian — đã sao chép sẵn Markdown vào bộ nhớ tạm.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final store = widget.communityStore;
    final groups = store?.visibleGroups ?? const [];

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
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
                    child: Text(
                      'Tạo trích dẫn',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),

              // Thẻ trích dẫn xem trước (có thể lưu thành ảnh PNG 3x nét cao)
              RepaintBoundary(
                key: _cardKey,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                  decoration: BoxDecoration(
                    color: _style.bg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _style.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '“',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontSize: 38,
                          height: 0.7,
                          color: _style.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.quote.trim(),
                        textAlign: TextAlign.justify,
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontSize: 16,
                          height: 1.62,
                          color: _style.fg,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: 34,
                        height: 2,
                        color: _style.accent,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.bookTitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _style.fg,
                        ),
                      ),
                      Text(
                        '${widget.chapterTitle} · ${widget.author}',
                        style: TextStyle(
                          fontSize: 11,
                          color: _style.fg.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Chọn nền thẻ trích dẫn
              Row(
                children: _QuoteCardStyle.values.map((s) {
                  final active = s == _style;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s.label),
                      selected: active,
                      onSelected: (_) => setState(() => _style = s),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.sm),

              TextField(
                controller: _noteController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Thêm suy ngẫm ngắn (tùy chọn)...',
                  filled: true,
                  fillColor: palette.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    borderSide: BorderSide(color: palette.border),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // 1. Gửi nhóm nhỏ
              if (groups.isNotEmpty) ...[
                Text(
                  'Gửi qua nhóm nhỏ',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: groups.map((g) {
                    return ChoiceChip(
                      label: Text(g.name),
                      selected: g.id == _selectedGroupId,
                      onSelected: (_) =>
                          setState(() => _selectedGroupId = g.id),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.accentOnColor,
                    ),
                    onPressed: _sendToGroup,
                    icon: const Icon(Icons.groups_rounded, size: 18),
                    label: const Text('Gửi trích dẫn sang nhóm nhỏ'),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // 2. Mạng xã hội
              Text(
                'Đưa lên mạng xã hội',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _savingImage ? null : _saveQuoteCardPng,
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: Text(_savingImage ? 'Đang xuất...' : 'Lưu ảnh thẻ'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _copySocialText,
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Chép lời trích'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // 3. Obsidian
              Text(
                'Đưa vào Obsidian',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _openInObsidian,
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Mở Obsidian'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _copyObsidianMarkdown,
                      icon: const Icon(Icons.description_outlined, size: 18),
                      label: const Text('Chép Markdown'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
