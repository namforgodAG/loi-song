# Hướng dẫn tạo tài khoản Supabase & gắn vào ứng dụng Lời Sống

> Tài liệu viết ngắn gọn, dễ hiểu dành cho người không biết code. Gói miễn phí của Supabase đủ dùng cho hội thánh nhỏ và vừa.

## Bước 1: Tạo tài khoản Supabase (miễn phí)
1. Truy cập https://supabase.com và bấm **Start your project**.
2. Đăng nhập bằng tài khoản GitHub hoặc Email của bạn.
3. Bấm **New project**:
   - **Name:** `loi-song-hoi-thanh`
   - **Database Password:** tự đặt một mật khẩu mạnh và lưu lại nơi an toàn.
   - **Region:** chọn **Singapore (Southeast Asia)** để tốc độ tải tại Việt Nam nhanh nhất.
4. Chờ khoảng 1–2 phút để hệ thống khởi tạo xong.

## Bước 2: Tạo cấu trúc cơ sở dữ liệu bảo mật (chỉ cần copy–paste)
1. Ở thanh bên trái, chọn **SQL Editor** → bấm **New query**.
2. Mở file `supabase/schema.sql` trong dự án này, copy toàn bộ nội dung rồi dán vào ô SQL Editor.
3. Bấm nút **Run** (màu xanh).
4. Khi thấy dòng *Success. No rows returned*, toàn bộ bảng dữ liệu và quy tắc bảo mật (**mỗi nhóm chỉ thấy dữ liệu của nhóm mình**) đã sẵn sàng!

## Bước 3: Bật đăng nhập (Google / Apple / Email)
1. Ở thanh bên trái, chọn **Authentication** → **Providers**.
2. **Email:** bật mặc định sẵn rồi — có thể dùng ngay.
3. **Google:** bật công tắc *Enable Google* và làm theo hướng dẫn dán *Client ID* / *Client Secret* từ Google Cloud Console.
4. **Apple:** bật công tắc *Enable Apple* khi bạn đã có tài khoản Apple Developer để phát hành lên App Store.

## Bước 4: Lấy 2 thông tin kết nối để gửi cho Antigravity gắn vào app
1. Vào **Project Settings** (biểu tượng bánh răng) → **API**.
2. Copy 2 dòng:
   - **Project URL** (dạng `https://xxxx.supabase.co`)
   - **anon public key** (khóa công khai an toàn dùng cho ứng dụng điện thoại)
   - *Lưu ý bảo mật:* **KHÔNG BAO GIỜ** gửi hoặc dán `service_role key` vào ứng dụng hay khung chat!
3. Nhắn cho Antigravity:
   > *"Hãy kết nối app Lời Sống với Supabase bằng `supabase_flutter` và tạo sẵn file cấu hình `.env` để tôi điền URL và anon key."*
