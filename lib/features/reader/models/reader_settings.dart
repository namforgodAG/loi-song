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
    this.brightness = 1.0,
  });

  final double fontSize;
  final double lineHeight;
  final ReaderFontFamily fontFamily;
  final ReaderLayoutMode layoutMode;
  final double brightness; // 0.35 -> 1.0

  ReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    ReaderFontFamily? fontFamily,
    ReaderLayoutMode? layoutMode,
    double? brightness,
  }) {
    return ReaderSettings(
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      fontFamily: fontFamily ?? this.fontFamily,
      layoutMode: layoutMode ?? this.layoutMode,
      brightness: brightness ?? this.brightness,
    );
  }

  Map<String, dynamic> toJson() => {
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'fontFamily': fontFamily.name,
    'layoutMode': layoutMode.name,
    'brightness': brightness,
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
      brightness: (json['brightness'] as num?)?.toDouble() ?? 1.0,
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
  });

  final String blockId;
  final int chapterIndex;
  final String excerpt;
  final HighlightColor color;
  final String? note;

  ReaderHighlight copyWith({HighlightColor? color, String? note}) {
    return ReaderHighlight(
      blockId: blockId,
      chapterIndex: chapterIndex,
      excerpt: excerpt,
      color: color ?? this.color,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
    'blockId': blockId,
    'chapterIndex': chapterIndex,
    'excerpt': excerpt,
    'color': color.name,
    'note': note,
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
    );
  }
}
