# Hướng dẫn kiểm thử & phát hành ứng dụng **Lời Sống**
*(Viết ngắn gọn, dễ hiểu dành cho người không biết code)*

---

## 1. Cách cài bản dùng thử lên điện thoại Android (file APK)
1. Nhờ Antigravity (hoặc lập trình viên) xuất file cài đặt:
   ```bash
   flutter build apk --release
   ```
   File kết quả nằm tại: `build/app/outputs/flutter-apk/app-release.apk`.
2. Gửi file `app-release.apk` qua Google Drive / Telegram / Zalo cho 3–5 người trong hội thánh.
3. Trên điện thoại Android:
   - Mở file APK vừa tải → nếu máy hỏi *“Cho phép cài đặt ứng dụng từ nguồn không xác định”*, bấm **Cho phép** → **Cài đặt**.
   - Sau khi mở app thử xong, có thể tắt lại quyền cài nguồn ngoài để an toàn.

---

## 2. Cách cài bản dùng thử lên iPhone (TestFlight)
> *Lưu ý:* Apple yêu cầu có **tài khoản Apple Developer** (99 USD/năm) và **máy Mac có Xcode** (hoặc dịch vụ build cloud như Codemagic/GitHub Actions) để đẩy bản thử nghiệm lên TestFlight.

1. Tạo tài khoản tại https://developer.apple.com.
2. Vào **App Store Connect** (`https://appstoreconnect.apple.com`) → **My Apps** → bấm **+** → **New App**:
   - Tên app: `Lời Sống` (hoặc tên chính thức của hội thánh)
   - Bundle ID: `com.hoithanh.loisong`
3. Build bản iOS và tải lên (qua Xcode hoặc Codemagic):
   ```bash
   flutter build ipa --release
   ```
4. Trong **App Store Connect** → mục **TestFlight** → thêm **Internal Testing** (thành viên trong team) hoặc tạo **link mời công khai** gửi cho nhóm đọc thử trong hội thánh.
5. Người dùng iPhone chỉ cần cài app **TestFlight** từ App Store, bấm link mời là cài được ngay.

---

## 3. Checklist từng bước đưa app lên Google Play & Apple App Store

### A. Chuẩn bị chung (bắt buộc cho cả 2 kho ứng dụng)
- [ ] **Tên ứng dụng & Logo** (file PNG vuông `1024x1024`, không bo góc, không nền trong suốt cho iOS).
- [ ] **Mô tả ngắn & mô tả chi tiết** (tiếng Việt rõ ràng: đọc sách tĩnh nguyện, nghe audio, nhóm nhỏ, cầu thay).
- [ ] **Ảnh chụp màn hình thật từ app** (khuyến nghị 4–5 ảnh: *Thư viện*, *Trình đọc sách Sepia*, *Nghe TTS & Tham chiếu chéo*, *Nhóm nhỏ*, *Cầu thay*).
- [ ] **Trang Chính sách bảo mật (Privacy Policy)** công khai trên web (có thể tạo miễn phí bằng Google Sites/Notion/GitHub Pages), ghi rõ: app thu thập gì (email/tên khi đăng nhập, ghi chú, lời cầu thay), dùng để làm gì, và **không bán dữ liệu cho bên thứ ba**.
- [ ] **Bản quyền sách & nội dung:** đảm bảo mọi file EPUB/video đưa vào app đều thuộc bản quyền hội thánh hoặc được phép chia sẻ.

### B. Checklist Google Play Store (25 USD trả 1 lần)
- [ ] Đăng ký tài khoản **Google Play Console** (`https://play.google.com/console`).
- [ ] Xuất file phát hành định dạng `.aab` (Google Play ưu tiên `.aab` thay vì `.apk`):
  ```bash
  flutter build appbundle --release
  ```
- [ ] Khai báo **Data safety** (khớp với trang Chính sách bảo mật) và **Content rating** (độ tuổi phù hợp).
- [ ] *Lưu ý cho tài khoản cá nhân mới:* Google yêu cầu **closed testing tối thiểu 12–20 người thử nghiệm liên tục trong 14 ngày** trước khi cho phép phát hành công khai. Tài khoản tổ chức (Organization) thường được bỏ qua bước này.

### C. Checklist Apple App Store (99 USD/năm)
- [ ] Hoàn thiện thông tin trên **App Store Connect** (App Privacy, Age Rating, ảnh chụp màn hình 6.7" và 6.5").
- [ ] **Bắt buộc cho app có cộng đồng (Nhóm nhỏ / Cầu thay):**
  - Có nút **Báo cáo nội dung (Report)** và **Chặn người dùng (Block)** để duyệt nội dung thảo luận (tiêu chuẩn UGC của Apple).
  - Có nút **Xóa tài khoản (Delete Account)** ngay trong tab **Cá nhân** (bắt buộc nếu app cho phép tạo tài khoản).
  - Đã có **Sign in with Apple** (vì app có nút Google Sign-In — chúng ta đã thiết kế sẵn trong `AuthSheet`).
- [ ] Cung cấp **tài khoản test** cho nhân viên duyệt app của Apple để họ đăng nhập và kiểm tra các tab *Nhóm nhỏ*, *Cầu thay*.

---

## 4. Lộ trình gợi ý để không bị quá tải
1. **Tuần 1:** Cài file APK cho 5 người dùng Android thử đọc 2 sách EPUB mẫu + góp ý cỡ chữ/màu sắc.
2. **Tuần 2:** Kết nối Supabase thật theo file `docs/HUONG_DAN_SUPABASE.md` và bổ sung nút **Xóa tài khoản / Báo cáo bài viết**.
3. **Tuần 3:** Mở thử nghiệm **TestFlight** & **Google Play Closed Testing** cho 15–20 thành viên hội thánh.
4. **Tuần 4:** Sửa các góp ý nhỏ → bấm gửi duyệt phát hành chính thức!
