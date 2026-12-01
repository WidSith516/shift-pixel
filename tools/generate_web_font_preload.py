from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "prototype"
IMPORT = PROJECT / "fonts" / "NotoSansSC-Regular.ttf.import"
EXCLUDED = {".godot", "tests"}
CJK_RANGES = ((0x3400, 0x4DBF), (0x4E00, 0x9FFF), (0xF900, 0xFAFF))
PUNCT_RANGES = ((0x3000, 0x303F), (0xFF00, 0xFFEF))
SIZES = (13, 16, 24, 38, 52)


def wanted(codepoint: int) -> bool:
    return codepoint < 0x80 or any(lo <= codepoint <= hi for lo, hi in (*CJK_RANGES, *PUNCT_RANGES))


def main() -> None:
    if not IMPORT.is_file():
        raise SystemExit("Noto font import file is missing")
    source = IMPORT.read_text(encoding="utf-8")
    if source.count("preload=[]") != 1:
        raise SystemExit("Unexpected font preload import setting; refusing replacement")

    chars = {chr(c) for c in range(0x20, 0x7F)}
    for path in PROJECT.rglob("*"):
        if not path.is_file() or any(part in EXCLUDED for part in path.relative_to(PROJECT).parts):
            continue
        if path.suffix.lower() not in {".gd", ".csv", ".json", ".tscn", ".tres", ".txt", ".cfg"}:
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        chars.update(ch for ch in text if wanted(ord(ch)))

    ordered = "".join(sorted(chars, key=ord))
    # Importer configuration uses Variant syntax; JSON string escaping is valid for it.
    configs = []
    for size in SIZES:
        configs.append(
            '{ "chars": [' + json.dumps(ordered, ensure_ascii=False) +
            '], "glyphs": [], "name": "Release UI", "size": Vector2i(' + str(size) +
            ', 0), &"variation_embolden": 0.0 }'
        )
    preload = "preload=[" + ",\n".join(configs) + "]"
    updated = source.replace("preload=[]", preload, 1)
    IMPORT.write_text(updated, encoding="utf-8", newline="\n")
    print(json.dumps({"font_import": str(IMPORT), "unique_characters": len(ordered), "sizes": SIZES}, ensure_ascii=False))


if __name__ == "__main__":
    main()
