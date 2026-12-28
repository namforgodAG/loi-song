#!/usr/bin/env python3
"""
Tạo file audio giọng Miền Nam Việt Nam (VieNeu-TTS / Neu-TTS) để NHÚNG THẲNG VÀO APP,
chạy 100% offline trên Android & iOS mà KHÔNG CẦN MÁY CHỦ.

Cách chạy trên máy tính (Windows / macOS / Linux):
  1. pip install vieneu soundfile
  2. python3 scripts/generate_vieneu_audio.py assets/books/suoi_nguon_binh_an.epub b1 --voice "Thùy Dung"
  3. Mở pubspec.yaml và thêm thư mục: assets/audio/b1/
  4. Build lại app là nghe giọng Miền Nam offline trên mọi điện thoại!
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET


def extract_paragraphs_from_epub(epub_path: Path) -> list[str]:
    paragraphs: list[str] = []
    with zipfile.ZipFile(epub_path, "r") as zf:
        xhtml_names = sorted(
            n for n in zf.namelist()
            if n.lower().endswith((".xhtml", ".html"))
            and "nav" not in os.path.basename(n).lower()
            and "toc" not in os.path.basename(n).lower()
        )
        for name in xhtml_names:
            raw = zf.read(name).decode("utf-8", errors="ignore")
            try:
                root = ET.fromstring(raw)
            except ET.ParseError:
                continue
            for el in root.iter():
                tag = el.tag.split("}")[-1].lower()
                if tag in ("h1", "h2", "h3", "p", "blockquote"):
                    text = re.sub(r"\s+", " ", "".join(el.itertext())).strip()
                    if text:
                        paragraphs.append(text)
    return paragraphs


import unicodedata


def slugify_voice(voice: str) -> str:
    normalized = unicodedata.normalize("NFD", voice.strip().lower())
    without_marks = "".join(ch for ch in normalized if unicodedata.category(ch) != "Mn")
    without_marks = without_marks.replace("đ", "d")
    return re.sub(r"[^a-z0-9]+", "_", without_marks).strip("_")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Tạo audio giọng nữ Miền Nam VieNeu-TTS (mặc định: Thục Đoan) nhúng offline vào ứng dụng Thiên Thư."
    )
    parser.add_argument("epub", type=Path, help="Đường dẫn tới file .epub")
    parser.add_argument("book_id", help="ID sách trong MockData (ví dụ: b1, b2)")
    parser.add_argument(
        "--voice",
        default="Thục Đoan",
        help="Tên giọng Miền Nam VieNeu-TTS (mặc định: Thục Đoan)",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=Path("assets/audio"),
        help="Thư mục đầu ra (mặc định: assets/audio)",
    )
    args = parser.parse_args()

    paragraphs = extract_paragraphs_from_epub(args.epub)
    if not paragraphs:
        raise SystemExit("Không tìm thấy đoạn văn nào trong file EPUB.")

    voice_slug = slugify_voice(args.voice)
    target_dir = args.out / args.book_id / voice_slug
    target_dir.mkdir(parents=True, exist_ok=True)

    import soundfile as sf
    from vieneu import Vieneu  # type: ignore

    print(f"Đang khởi tạo VieNeu-TTS (giọng: {args.voice} -> {voice_slug})...")
    tts = Vieneu()
    sample_rate = getattr(tts, "sample_rate", 48000)

    segments: dict[str, str] = {}
    for idx, text in enumerate(paragraphs, start=1):
        digest = hashlib.sha1(text.encode("utf-8")).hexdigest()[:10]
        filename = f"seg_{idx:03d}_{digest}.wav"
        filepath = target_dir / filename
        if not filepath.exists():
            print(f"[{idx}/{len(paragraphs)}] Đang tạo: {filename}")
            audio = tts.infer(text=text, voice=args.voice)
            sf.write(filepath, audio, sample_rate, format="WAV")
        segments[text] = f"assets/audio/{args.book_id}/{voice_slug}/{filename}"

    manifest = {
        "book_id": args.book_id,
        "voice": args.voice,
        "voice_slug": voice_slug,
        "engine": "VieNeu-TTS v3 Turbo",
        "segments": segments,
    }
    manifest_path = target_dir / "manifest.json"
    manifest_path.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(f"Hoàn tất! Đã lưu {len(segments)} đoạn audio giọng {args.voice} vào {manifest_path}")


if __name__ == "__main__":
    main()
