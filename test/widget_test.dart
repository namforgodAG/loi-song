import 'package:flutter_test/flutter_test.dart';
import 'package:loi_song/app.dart';

void main() {
  testWidgets(
    'Hiển thị 2 tab chính (Thư viện, Cộng đồng) và 3 mục con trong Cộng đồng',
    (tester) async {
      await tester.pumpWidget(const LoiSongApp());

      // Kiểm tra 2 tab chính ở thanh dưới cùng
      expect(find.text('Thư viện'), findsWidgets);
      expect(find.text('Cộng đồng'), findsOneWidget);

      // Chuyển sang tab Cộng đồng
      await tester.tap(find.text('Cộng đồng'));
      await tester.pumpAndSettle();

      // Kiểm tra 3 mục con gom chung trong Cộng đồng
      expect(find.text('Nhóm nhỏ'), findsWidgets);
      expect(find.text('Cầu thay'), findsWidgets);
      expect(find.text('Cá nhân'), findsOneWidget);

      // Mở mục con Cầu thay
      await tester.tap(find.text('Cầu thay').first);
      await tester.pumpAndSettle();
      expect(find.text('Cùng nhau hiệp nguyện'), findsOneWidget);

      // Mở mục con Cá nhân và đổi sang giao diện Sepia
      await tester.tap(find.text('Cá nhân'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sepia'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sepia'));
      await tester.pumpAndSettle();
      expect(
        find.text('Nền vàng kem ấm áp giống trang sách giấy'),
        findsOneWidget,
      );
    },
  );
}
