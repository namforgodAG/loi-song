import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/core/theme/app_colors.dart';
import 'package:loi_song/core/theme/app_theme.dart';
import 'package:loi_song/data/state/community_store.dart';
import 'package:loi_song/data/state/library_store.dart';
import 'package:loi_song/features/library/library_screen.dart';
import 'package:loi_song/features/offline/offline_library_service.dart';
import 'package:loi_song/features/reader/services/tts/tts_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Mở bảng tinh chỉnh giao diện tại Thư viện và đổi sang Danh sách', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fromMode(ReadingThemeMode.light),
        home: Scaffold(
          body: LibraryScreen(
            currentThemeMode: ReadingThemeMode.light,
            onThemeModeChanged: (_) {},
            communityStore: CommunityStore(),
            libraryStore: LibraryStore(),
            offlineService: OfflineLibraryService(),
            ttsSettingsStore: TtsSettingsStore(),
            onQuoteSentToGroup: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tinh chỉnh giao diện'));
    await tester.pumpAndSettle();

    expect(find.text('Tinh chỉnh giao diện Thư viện'), findsOneWidget);
    expect(find.text('Lưới 2 cột'), findsOneWidget);
    expect(find.text('Lưới 3 cột'), findsOneWidget);
    expect(find.text('Danh sách'), findsOneWidget);

    await tester.tap(find.text('Danh sách'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hiện mục “Video bài học”'));
    await tester.pumpAndSettle();

    // Đóng bottom sheet
    Navigator.of(tester.element(find.text('Tinh chỉnh giao diện Thư viện'))).pop();
    await tester.pumpAndSettle();

    expect(find.text('Video bài học'), findsNothing);
  });
}
