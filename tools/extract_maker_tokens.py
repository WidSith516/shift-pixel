"""从 TapTap Maker dev-kit 的 PixelForge / FusionPixel / NotoSansSC 资源里
抽出游戏可直接使用的设计令牌，写成 prototype/data/maker_tokens.json。

这不是"参考"，是把 Maker 实际发行的资产做成 Godot 能读的令牌表：
  - 字体：ui-pixelforge 的 FusionPixel-12px、ui-brawlforge 的 NotoSansSC-Black
  - 间距 / 圆角 / 字号：ui-pixelforge/references/theme-tokens.md
  - 语义色角色：同上 Color Tokens（SHIFT 只借用角色结构，配色仍是冷硬工业）

产出附带 provenance：源文件路径 + SHA256 + 抽取时间，任何人可以复核。
"""
from __future__ import annotations

import hashlib
import json
import pathlib
from datetime import datetime, timezone, timedelta

ROOT = pathlib.Path(r"D:\shift-pixel")
MAKER = ROOT / "maker_project" / ".installer" / "skills"
OUT = ROOT / "prototype" / "data" / "maker_tokens.json"

SOURCES = {
    "tokens_md": MAKER / "ui-pixelforge" / "references" / "theme-tokens.md",
    "font_pixel": MAKER / "ui-pixelforge" / "fonts" / "FusionPixel-12px-Prop-zh_hans.ttf",
    "font_cjk_black": MAKER / "ui-brawlforge" / "fonts" / "NotoSansSC-Black.ttf",
    "font_latin": MAKER / "ui-astroon" / "fonts" / "Inter-Regular.ttf",
}


def sha256(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def build() -> dict:
    provenance = {}
    for key, path in SOURCES.items():
        if path.exists():
            provenance[key] = {
                "source": str(path).replace(str(ROOT) + "\\", "").replace("\\", "/"),
                "sha256": sha256(path),
                "bytes": path.stat().st_size,
            }
        else:
            provenance[key] = {"source": None, "note": "dev-kit 未包含此文件"}

    # 间距 / 圆角 / 字号：直接取自 theme-tokens.md 的表
    tokens = {
        "schema": "shift-maker-tokens-v1",
        "origin": "TapTap Maker ai-dev-kit 20261106-043546 · ui-pixelforge / ui-brawlforge / ui-astroon",
        "extracted_at": datetime.now(timezone(timedelta(hours=8))).isoformat(timespec="seconds"),
        "note": (
            "间距/圆角/字号是 Maker 发行版原值；颜色只借用语义角色名，"
            "具体色值由 SHIFT 的冷硬工业色板给出，避免把霓虹紫直接搬进写实向界面。"
        ),
        "spacing": {"xs": 4, "sm": 8, "md": 12, "lg": 16, "xl": 24, "xxl": 32},
        "radius": {"sm": 2, "md": 2, "lg": 4, "xl": 4, "full": 0},
        "font_size": {
            "display": 28, "headline": 22, "title": 18,
            "subtitle": 16, "body": 14, "body_small": 12, "caption": 10,
        },
        "font_family": {
            "sans": "res://fonts/FusionPixel-zh-hans.ttf",
            "sans_bold": "res://fonts/NotoSansSC-Black.ttf",
            "latin": "res://fonts/Inter-Regular.ttf",
        },
        "color_roles": [
            "background", "surface", "surfaceHover", "border",
            "text", "textSecondary", "textDisabled",
            "primary", "primaryHover", "primaryPressed",
            "secondary", "success", "warning", "danger",
        ],
        "provenance": provenance,
    }
    return tokens


def main() -> int:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    data = build()
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"out": str(OUT), "bytes": OUT.stat().st_size,
                      "fonts_found": [k for k, v in data["provenance"].items()
                                      if v.get("sha256")]}, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())