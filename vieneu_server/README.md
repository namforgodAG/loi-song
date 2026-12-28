# Hướng dẫn cài đặt giọng đọc **Miền Nam Việt Nam** từ **VieNeu-TTS (Neu-TTS)**

**VieNeu-TTS** (mã nguồn mở Apache-2.0, kế thừa kiến trúc NeuTTS Air: https://github.com/pnnbao97/VieNeu-TTS) có sẵn **8 giọng đọc Miền Nam** tự nhiên, chạy được trên CPU (không cần GPU đắt tiền). Khi chạy thành máy chủ riêng cho hội thánh, **mọi điện thoại Android và iOS đều nghe đúng một giọng Miền Nam thống nhất**, không phụ thuộc giọng đọc mặc định của máy.

## Danh sách giọng Miền Nam có sẵn trong app
- **Thùy Dung** *(Nữ Miền Nam — khuyên dùng, đặt làm mặc định)*
- **Thái Sơn**, **Minh Triết**, **Đức Trí**, **Adam** *(Nam Miền Nam)*
- **Thục Đoan**, **Mỹ Duyên**, **Kim Thanh** *(Nữ Miền Nam)*

## Cách 1: Chạy trực tiếp trên máy tính (Ubuntu / macOS / Windows)
```bash
cd vieneu_server
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
uvicorn server:app --host 0.0.0.0 --port 8000
```
*(Trên Ubuntu cần cài thêm `sudo apt install espeak-ng libsndfile1` trước khi chạy).*

## Cách 2: Chạy bằng Docker (khuyên dùng cho VPS hội thánh)
```bash
cd vieneu_server
docker build -t loi-song-vieneu-tts .
docker run -d -p 8000:8000 --name vieneu-tts loi-song-vieneu-tts
```

## Bước gắn vào ứng dụng Lời Sống
1. Mở app **Lời Sống** → vào **Cộng đồng → Cá nhân**.
2. Ở mục **Giọng đọc AI (VieNeu-TTS Miền Nam)**:
   - Bật chọn **VieNeu-TTS (Miền Nam)**.
   - Chọn giọng yêu thích (mặc định **Thùy Dung**).
   - Điền địa chỉ máy chủ (ví dụ `http://192.168.1.10:8000` khi thử trong Wi-Fi nhà, hoặc `https://tts.hoithanh.vn` khi đưa lên mạng) → bấm **Lưu**.
3. Mở bất kỳ cuốn sách nào → bấm **🎧** để nghe ngay!
