import 'package:flutter/material.dart';

enum ReaderFontFamily {
  serif('Có chân', 'Lora'),
  sansSerif('Không chân', 'Inter');

  const ReaderFontFamily(this.label, this.fontName);
  final String label;
  final String fontName;
}

enum ReaderLayoutMode {
  scroll('Cuộn dọc'),
  paged('Lật trang');

  const ReaderLayoutMode(this.label);
  final String label;
}

enum ReaderTextAlign {
  left('Trái', TextAlign.left, 'left'),
  justify('Căn đều', TextAlign.justify, 'justify'),
  center('Giữa', TextAlign.center, 'center');

  const ReaderTextAlign(this.label, this.flutterAlign, this.cssValue);
  final String label;
  final TextAlign flutterAlign;
  final String cssValue;
}

enum HighlightColor {
  yellow('Vàng', Color(0xFFFFE082), Color(0x66FFD54F)),
  green('Xanh lá', Color(0xFFA5D6A7), Color(0x5581C784)),
  blue('Xanh dương', Color(0xFF90CAF9), Color(0x5564B5F6)),
  pink('Hồng', Color(0xFFF48FB1), Color(0x55F06292));

  const HighlightColor(this.label, this.swatch, this.background);
  final String label;
  final Color swatch;
  final Color background;
}

@immutable
class ReaderSettings {
  const ReaderSettings({
    this.fontSize = 18.0,
    this.lineHeight = 1.75,
    this.fontFamily = ReaderFontFamily.serif,
    this.layoutMode = ReaderLayoutMode.scroll,
    this.textAlign = ReaderTextAlign.justify,
    this.brightness = 1.0,
    this.pageMargin = 0.5,
  });

  final double fontSize;
  final double lineHeight;
  final ReaderFontFamily fontFamily;
  final ReaderLayoutMode layoutMode;
  final ReaderTextAlign textAlign;
  final double brightness; // 0.35 -> 1.0

  /// Hệ số căn lề ngang (margin/padding) so với màn hình thiết bị:
  /// `0.1` (sát lề) -> **`0.5` (mặc định cân đối chuẩn sách)** -> `1.0` (rộng học thuật).
  final double pageMargin;

  /// Tính khoảng đệm ngang (px/dp mỗi bên) theo chiều rộng màn hình thiết bị.
  double horizontalPaddingFor(double screenWidth) {
    final safeW = screenWidth <= 0 ? 390.0 : screenWidth;
    final m = pageMargin.clamp(0.1, 1.0);
    return (safeW * 0.12 * m).clamp(8.0, safeW * 0.24);
  }

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    ReaderFontFamily? fontFamily,
    ReaderLayoutMode? layoutMode,
    ReaderTextAlign? textAlign,
    double? brightness,
    double? pageMargin,
  }) {
    return ReaderSettings(
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      fontFamily: fontFamily ?? this.fontFamily,
      layoutMode: layoutMode ?? this.layoutMode,
      textAlign: textAlign ?? this.textAlign,
      brightness: brightness ?? this.brightness,
      pageMargin: pageMargin ?? this.pageMargin,
    );
  }

  Map<String, dynamic> toJson() => {
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'fontFamily': fontFamily.name,
    'layoutMode': layoutMode.name,
    'textAlign': textAlign.name,
    'brightness': brightness,
    'pageMargin': pageMargin,
  };

  factory ReaderSettings.fromJson(Map<String, dynamic> json) {
    return ReaderSettings(
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 18.0,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.75,
      fontFamily: ReaderFontFamily.values.firstWhere(
        (e) => e.name == json['fontFamily'],
        orElse: () => ReaderFontFamily.serif,
      ),
      layoutMode: ReaderLayoutMode.values.firstWhere(
        (e) => e.name == json['layoutMode'],
        orElse: () => ReaderLayoutMode.scroll,
      ),
      textAlign: ReaderTextAlign.values.firstWhere(
        (e) => e.name == json['textAlign'],
        orElse: () => ReaderTextAlign.justify,
      ),
      brightness: (json['brightness'] as num?)?.toDouble() ?? 1.0,
      pageMargin: ((json['pageMargin'] as num?)?.toDouble() ?? 0.5).clamp(
        0.1,
        1.0,
      ),
    );
  }
}

@immutable
class ReadingPosition {
  const ReadingPosition({
    required this.chapterIndex,
    required this.blockIndex,
    required this.progress,
  });

  final int chapterIndex;
  final int blockIndex;
  final double progress;

  Map<String, dynamic> toJson() => {
    'chapterIndex': chapterIndex,
    'blockIndex': blockIndex,
    'progress': progress,
  };

  factory ReadingPosition.fromJson(Map<String, dynamic> json) {
    return ReadingPosition(
      chapterIndex: (json['chapterIndex'] as num?)?.toInt() ?? 0,
      blockIndex: (json['blockIndex'] as num?)?.toInt() ?? 0,
      progress: (json['progress'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

@immutable
class ReaderBookmark {
  const ReaderBookmark({
    required this.chapterIndex,
    required this.chapterTitle,
    required this.createdAtIso,
  });

  final int chapterIndex;
  final String chapterTitle;
  final String createdAtIso;

  Map<String, dynamic> toJson() => {
    'chapterIndex': chapterIndex,
    'chapterTitle': chapterTitle,
    'createdAtIso': createdAtIso,
  };

  factory ReaderBookmark.fromJson(Map<String, dynamic> json) {
    return ReaderBookmark(
      chapterIndex: (json['chapterIndex'] as num?)?.toInt() ?? 0,
      chapterTitle: (json['chapterTitle'] as String?) ?? '',
      createdAtIso: (json['createdAtIso'] as String?) ?? '',
    );
  }
}

@immutable
class ReaderHighlight {
  const ReaderHighlight({
    required this.blockId,
    required this.chapterIndex,
    required this.excerpt,
    required this.color,
    this.note,
    this.selectedText,
    this.startOffset,
    this.endOffset,
  });

  final String blockId;
  final int chapterIndex;
  final String excerpt;
  final HighlightColor color;
  final String? note;

  /// Cụm từ được người dùng bôi đen để tô sáng chính xác trong đoạn văn.
  final String? selectedText;
  final int? startOffset;
  final int? endOffset;

  bool get isPhraseHighlight =>
      (startOffset != null && endOffset != null && endOffset! > startOffset!) ||
      (selectedText != null && selectedText!.trim().isNotEmpty);

  ReaderHighlight copyWith({
    HighlightColor? color,
    String? note,
    String? selectedText,
    int? startOffset,
    int? endOffset,
  }) {
    return ReaderHighlight(
      blockId: blockId,
      chapterIndex: chapterIndex,
      excerpt: excerpt,
      color: color ?? this.color,
      note: note ?? this.note,
      selectedText: selectedText ?? this.selectedText,
      startOffset: startOffset ?? this.startOffset,
      endOffset: endOffset ?? this.endOffset,
    );
  }

  Map<String, dynamic> toJson() => {
    'blockId': blockId,
    'chapterIndex': chapterIndex,
    'excerpt': excerpt,
    'color': color.name,
    'note': note,
    'selectedText': selectedText,
    'startOffset': startOffset,
    'endOffset': endOffset,
  };

  factory ReaderHighlight.fromJson(Map<String, dynamic> json) {
    return ReaderHighlight(
      blockId: (json['blockId'] as String?) ?? '',
      chapterIndex: (json['chapterIndex'] as num?)?.toInt() ?? 0,
      excerpt: (json['excerpt'] as String?) ?? '',
      color: HighlightColor.values.firstWhere(
        (e) => e.name == json['color'],
        orElse: () => HighlightColor.yellow,
      ),
      note: json['note'] as String?,
      selectedText: json['selectedText'] as String?,
      startOffset: (json['startOffset'] as num?)?.toInt(),
      endOffset: (json['endOffset'] as num?)?.toInt(),
    );
  }
}
