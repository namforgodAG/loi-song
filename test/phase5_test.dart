import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/features/offline/offline_library_service.dart';
import 'package:loi_song/features/video/models/video_lesson.dart';
import 'package:loi_song/features/video/services/video_progress_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('VideoProgressStorage lưu và khôi phục vị trí xem dở chính xác', () async {
    expect(await VideoProgressStorage.loadSeconds('v1'), 0);
    await VideoProgressStorage.saveSeconds('v1', 142);
    expect(await VideoProgressStorage.loadSeconds('v1'), 142);
    expect(VideoLesson.formatSeconds(142), '02:22');
  });

  test('OfflineLibraryService tải sách, xếp hàng offline và tự đồng bộ khi có mạng', () async {
    final service = OfflineLibraryService();
    await service.initialize();

    await service.toggleDownload('b1');
    expect(service.isDownloaded('b1'), isTrue);

    await service.setOnline(false);
    await service.enqueueChange(
      bookId: 'b1',
      type: SyncItemType.highlight,
      summary: 'Tô sáng chương 1',
    );
    expect(service.pendingCount, 1);

    await service.setOnline(true);
    expect(service.pendingCount, 0);
    expect(service.lastSyncedAt, isNotNull);

    service.dispose();
  });
}
