#!/usr/bin/env bash
set -euo pipefail

# Tạo toàn bộ file audio offline giọng nữ Miền Nam "Thục Đoan" từ VieNeu-TTS
# để nhúng trực tiếp vào ứng dụng Thiên Thư (không cần server, không lệ thuộc thiết bị).
#
# Yêu cầu: Python 3.10+ và đã cài:
#   pip install vieneu soundfile

VOICE="${1:-Thục Đoan}"

echo "=== Đang tạo giọng nữ Miền Nam: ${VOICE} (VieNeu-TTS) ==="
python3 scripts/generate_vieneu_audio.py assets/books/suoi_nguon_binh_an.epub b1 --voice "${VOICE}"
python3 scripts/generate_vieneu_audio.py assets/books/hanh_trinh_thi_thien.epub b2 --voice "${VOICE}"

echo ""
echo "Hoàn tất! Đã xuất âm thanh vào assets/audio/b1/thuc_doan/ và assets/audio/b2/thuc_doan/."
echo "Bước cuối: mở pubspec.yaml, thêm 2 dòng dưới mục assets:"
echo "  - assets/audio/b1/thuc_doan/"
echo "  - assets/audio/b2/thuc_doan/"
echo "Rồi build APK / đẩy GitHub để tích hợp thẳng vào app."
