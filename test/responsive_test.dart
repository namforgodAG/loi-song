import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/app.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const sizes = <String, Size>{
    'Điện thoại nhỏ (360x640)': Size(360, 640),
    'Điện thoại tiêu chuẩn (390x844)': Size(390, 844),
    'Máy tính bảng (834x1194)': Size(834, 1194),
  };

  for (final entry in sizes.entries) {
    testWidgets('Không tràn giao diện trên ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const LoiSongApp());
      await tester.pumpAndSettle();

      // Kiểm tra tab Thư viện
      expect(
        tester.takeException(),
        isNull,
        reason: 'Lỗi ở tab Thư viện (${entry.key})',
      );

      // Chuyển sang tab Cộng đồng và kiểm tra cả 3 mục con
      await tester.tap(find.text('Cộng đồng'));
      await tester.pumpAndSettle();

      for (final subTab in ['Nhóm nhỏ', 'Cầu thay', 'Đố vui', 'Cá nhân']) {
        await tester.tap(find.text(subTab).first);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Lỗi ở mục Cộng đồng > $subTab (${entry.key})',
        );
      }
    });
  }
}
