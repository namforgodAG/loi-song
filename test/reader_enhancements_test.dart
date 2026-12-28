import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/data/models/book.dart';
import 'package:loi_song/features/reader/models/cross_reference.dart';
import 'package:loi_song/features/reader/models/epub_document.dart';
import 'package:loi_song/features/reader/models/reader_settings.dart';
import 'package:loi_song/features/reader/services/cross_library_search.dart';
import 'package:loi_song/features/reader/services/tts/background_audio_bridge.dart';
import 'package:loi_song/features/reader/services/tts/tts_controller.dart';
import 'package:loi_song/features/reader/services/tts/tts_engine.dart';

class _WordFakeTtsEngine implements WordProgressTtsEngine {
  @override
  TtsProviderType get providerType => TtsProviderType.device;

  @override
  VoidCallback? onParagraphComplete;

  @override
  ValueChanged<String>? onError;

  @override
  TtsWordProgressCallback? onWordProgress;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> speak(String text, {required double speed}) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> dispose() async {}
}

class _FakeBridge extends BackgroundAudioBridge {
  final List<NowPlayingSnapshot> snapshots = [];

  @override
  Future<void> sync(NowPlayingSnapshot snapshot) async {
    snapshots.add(snapshot);
  }

  @override
  Future<void> stop() async {}
}

void main() {
  test('ReaderSettings và ReaderHighlight lưu đúng căn đều và cụm từ bôi đen', () {
    const settings = ReaderSettings(textAlign: ReaderTextAlign.justify);
    final decoded = ReaderSettings.fromJson(jsonDecode(jsonEncode(settings.toJson())) as Map<String, dynamic>);
    expect(decoded.textAlign, ReaderTextAlign.justify);

    const hl = ReaderHighlight(
      blockId: 'ch0_b1',
      chapterIndex: 0,
      excerpt: 'bình an thật',
      color: HighlightColor.yellow,
      selectedText: 'bình an thật',
      startOffset: 10,
      endOffset: 22,
    );
    final decodedHl = ReaderHighlight.fromJson(jsonDecode(jsonEncode(hl.toJson())) as Map<String, dynamic>);
    expect(decodedHl.isPhraseHighlight, isTrue);
    expect(decodedHl.selectedText, 'bình an thật');
    expect(decodedHl.startOffset, 10);
    expect(decodedHl.endOffset, 22);
  });

  test('CrossLibrarySearch quét tất cả sách trong thư viện và tạo link Internet', () {
    final books = [
      const Book(
        id: 'b_cur',
        title: 'Sách Đang Đọc',
        author: 'A',
        category: 'Tĩnh nguyện',
        description: '',
        totalChapters: 1,
        currentChapter: 1,
        progress: 0,
        coverStartColor: Color(0xFF000000),
        coverEndColor: Color(0xFF111111),
        sampleParagraphs: ['Bình an thật ở trong Chúa.'],
      ),
      Book(
        id: 'b_imp',
        title: 'Sách Người Dùng Nhập',
        author: 'Tác Giả B',
        category: 'Đời sống',
        description: '',
        totalChapters: 1,
        currentChapter: 1,
        progress: 0,
        coverStartColor: const Color(0xFF222222),
        coverEndColor: const Color(0xFF333333),
        sampleParagraphs: const ['Hãy gìn giữ sự bình an thật trong tâm hồn mỗi ngày.'],
        originalBytes: Uint8List(0),
      ),
    ];

    final matches = CrossLibrarySearch.searchLibrary(
      phrase: 'bình an thật',
      libraryBooks: books,
      excludeBookId: 'b_cur',
    );
    expect(matches.length, 1);
    expect(matches.first.targetBookId, 'b_imp');
    expect(matches.first.title, 'Sách Người Dùng Nhập');

    final webLinks = CrossLibrarySearch.buildWebLinks('bình an thật');
    expect(webLinks.length, 4);
    expect(webLinks.every((w) => w.type == CrossReferenceType.web && (w.url?.startsWith('https://') ?? false)), isTrue);
  });

  test('TtsController tô sáng từng từ và đồng bộ trạng thái ra Lock Screen / Dynamic Island', () async {
    final engine = _WordFakeTtsEngine();
    final bridge = _FakeBridge();
    final controller = TtsController(
      engine: engine,
      backgroundBridge: bridge,
      bookTitle: 'Suối Nguồn Bình An',
      author: 'Mục sư Minh An',
      chapterTitle: 'Chương 1',
      voiceName: 'Thục Đoan',
    );

    controller.setChapterBlocks([
      const EpubBlock(
        id: 'b0',
        type: EpubBlockType.paragraph,
        runs: [InlineSpanRun(text: 'Chúa là Đấng chăn giữ tôi')],
      ),
    ]);

    await controller.openAndTogglePlay();
    expect(controller.activeWordRange, isNotNull);

    // Giả lập sự kiện đọc tới từ "chăn"
    engine.onWordProgress?.call(13, 17);
    expect(controller.activeWordRange, (13, 17));
    expect(controller.activeWordText, 'chăn');

    expect(bridge.snapshots.isNotEmpty, isTrue);
    final last = bridge.snapshots.last;
    expect(last.bookTitle, 'Suối Nguồn Bình An');
    expect(last.voiceName, 'Thục Đoan');
    expect(last.activeWord, 'chăn');
    expect(last.isPlaying, isTrue);

    controller.dispose();
  });
}
