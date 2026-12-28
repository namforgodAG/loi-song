import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum LibraryViewMode {
  grid2('Lưới 2 cột'),
  grid3('Lưới 3 cột'),
  list('Danh sách');

  const LibraryViewMode(this.label);
  final String label;
}

enum LibraryCoverScale {
  compact('Gọn', 0.86),
  normal('Vừa', 0.76),
  large('Lớn', 0.68);

  const LibraryCoverScale(this.label, this.childAspectRatio);
  final String label;
  final double childAspectRatio;
}

enum LibrarySortMode {
  newest('Mới thêm'),
  progress('Tiến độ đọc'),
  title('Tên A–Z'),
  author('Tác giả');

  const LibrarySortMode(this.label);
  final String label;
}

@immutable
class LibraryDisplaySettings {
  const LibraryDisplaySettings({
    this.viewMode = LibraryViewMode.grid2,
    this.coverScale = LibraryCoverScale.normal,
    this.sortBy = LibrarySortMode.newest,
    this.showCurrentlyReading = true,
    this.showFormatBadge = true,
    this.showProgressBar = true,
    this.showVideoSection = true,
  });

  final LibraryViewMode viewMode;
  final LibraryCoverScale coverScale;
  final LibrarySortMode sortBy;
  final bool showCurrentlyReading;
  final bool showFormatBadge;
  final bool showProgressBar;
  final bool showVideoSection;

  LibraryDisplaySettings copyWith({
    LibraryViewMode? viewMode,
    LibraryCoverScale? coverScale,
    LibrarySortMode? sortBy,
    bool? showCurrentlyReading,
    bool? showFormatBadge,
    bool? showProgressBar,
    bool? showVideoSection,
  }) {
    return LibraryDisplaySettings(
      viewMode: viewMode ?? this.viewMode,
      coverScale: coverScale ?? this.coverScale,
      sortBy: sortBy ?? this.sortBy,
      showCurrentlyReading: showCurrentlyReading ?? this.showCurrentlyReading,
      showFormatBadge: showFormatBadge ?? this.showFormatBadge,
      showProgressBar: showProgressBar ?? this.showProgressBar,
      showVideoSection: showVideoSection ?? this.showVideoSection,
    );
  }

  Map<String, dynamic> toJson() => {
    'viewMode': viewMode.name,
    'coverScale': coverScale.name,
    'sortBy': sortBy.name,
    'showCurrentlyReading': showCurrentlyReading,
    'showFormatBadge': showFormatBadge,
    'showProgressBar': showProgressBar,
    'showVideoSection': showVideoSection,
  };

  factory LibraryDisplaySettings.fromJson(Map<String, dynamic> json) {
    return LibraryDisplaySettings(
      viewMode: LibraryViewMode.values.firstWhere(
        (e) => e.name == json['viewMode'],
        orElse: () => LibraryViewMode.grid2,
      ),
      coverScale: LibraryCoverScale.values.firstWhere(
        (e) => e.name == json['coverScale'],
        orElse: () => LibraryCoverScale.normal,
      ),
      sortBy: LibrarySortMode.values.firstWhere(
        (e) => e.name == json['sortBy'],
        orElse: () => LibrarySortMode.newest,
      ),
      showCurrentlyReading: json['showCurrentlyReading'] as bool? ?? true,
      showFormatBadge: json['showFormatBadge'] as bool? ?? true,
      showProgressBar: json['showProgressBar'] as bool? ?? true,
      showVideoSection: json['showVideoSection'] as bool? ?? true,
    );
  }
}

class LibraryDisplayStore extends ChangeNotifier {
  static const _prefsKey = 'library_display_settings_v1';

  LibraryDisplaySettings _settings = const LibraryDisplaySettings();

  LibraryDisplaySettings get settings => _settings;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _settings = LibraryDisplaySettings.fromJson(decoded);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> update(LibraryDisplaySettings next) async {
    _settings = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(next.toJson()));
  }

  Future<void> reset() => update(const LibraryDisplaySettings());
}
