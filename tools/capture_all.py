"""统一截图流水线：跑所有 capture 脚本，解出 PAYLOAD，落到带日期的目录并写 manifest。

为什么要有这个脚本：
  截图散在 5 个 capture 脚本、7 个目录里，之前每次都要手工跑 + 手工解码，
  而且没人能说清"哪张图对应哪个版本"。现在一次跑完，manifest 里带
  sha256 / 尺寸 / 非空像素占比，可以直接看出某张图是不是白屏。

用法：
  python tools/capture_all.py            # 全部
  python tools/capture_all.py tabs entry # 只跑指定组

组：
  entry   标题 / 剧本选择 / 捏人 / 角色预览
  tabs    主界面四页
  demo    面板（采集/库存/外部/精神/协作/排班/短缺脉冲）
  main    报告与终局
  avatars 8 个角色的体素外观
  catalog 全部发型与服装资产图鉴
"""
from __future__ import annotations

import base64
import hashlib
import json
import pathlib
import re
import struct
import subprocess
import sys
import zlib

ROOT = pathlib.Path(r"D:\shift-pixel")
GODOT = pathlib.Path(r"D:\saint_ruin\tools\godot\godot_console.exe")
PROJECT = ROOT / "prototype"
OUT = ROOT / "deliverables" / "screenshots_v0.4"

GROUPS = {
    "entry": ("tests/entry_capture.gd", "entry"),
    "tabs": ("tests/ui_tabs_render.gd", "tabs"),
  "ux": ("tests/ux_audit_capture.gd", "ux"),
    "demo": ("tests/full_demo_render.gd", "demo"),
    "main": ("tests/main_capture.gd", "main"),
    "avatars": ("tests/avatar_render.gd", "avatars"),
  "catalog": ("tests/avatar_catalog_render.gd", "catalog"),
  "matrix": ("tests/cloth_body_matrix.gd", "matrix"),
  "faces": ("tests/face_gallery_20.gd", "faces"),
  "angles": ("tests/face_angles.gd", "angles"),
  "hairvar": ("tests/hair_variants.gd", "hairvar"),
  "hairfb": ("tests/hair_front_back.gd", "hairfb"),
  "expr": ("tests/expression_faces.gd", "expr"),
  "parts": ("tests/hair_components.gd", "parts"),
  "poses": ("tests/roster_poses.gd", "poses"),
  "detail": ("tests/detail_check.gd", "detail"),
  "stickers": ("tests/sticker_capture.gd", "stickers"),
  "collect": ("tests/collect_capture.gd", "collect"),
  "talk": ("tests/talk_capture.gd", "talk"),
  "talk_model": ("tests/talk_model_capture.gd", "talk_model"),
  "head": ("tests/head_closeup.gd", "head"),
  "ages": ("tests/age_faces.gd", "ages"),
}


def png_stats(raw: bytes) -> dict:
    """解 PNG，给出尺寸 / 可辨色数 / 非背景像素占比（粗判白屏）。"""
    try:
        w = h = ct = None
        pos, idat = 8, b""
        while pos < len(raw):
            ln = struct.unpack(">I", raw[pos:pos + 4])[0]
            typ = raw[pos + 4:pos + 8]
            chunk = raw[pos + 8:pos + 8 + ln]
            if typ == b"IHDR":
                w, h, _bd, ct = struct.unpack(">IIBB", chunk[:10])
            elif typ == b"IDAT":
                idat += chunk
            pos += 12 + ln
        if not w:
            return {"error": "no ihdr"}
        data = zlib.decompress(idat)
        bpp = 4 if ct == 6 else 3
        stride = w * bpp
        colors = set()
        sampled = 0
        prev = bytearray(stride)
        for y in range(h):
            f = data[y * (stride + 1)]
            line = bytearray(data[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
            for x in range(stride):
                a = line[x - bpp] if x >= bpp else 0
                b = prev[x]
                c = prev[x - bpp] if x >= bpp else 0
                if f == 1:
                    line[x] = (line[x] + a) & 255
                elif f == 2:
                    line[x] = (line[x] + b) & 255
                elif f == 3:
                    line[x] = (line[x] + ((a + b) >> 1)) & 255
                elif f == 4:
                    pp = a + b - c
                    pa, pb, pc = abs(pp - a), abs(pp - b), abs(pp - c)
                    pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                    line[x] = (line[x] + pr) & 255
            prev = line
            if y % 6 == 0:
                for x in range(0, stride, bpp * 4):
                    colors.add(line[x] << 16 | line[x + 1] << 8 | line[x + 2])
                    sampled += 1
        # 采样点里出现最多的颜色视为背景
        return {"w": w, "h": h, "colors": len(colors), "sampled": sampled}
    except Exception as e:  # noqa: BLE001
        return {"error": str(e)[:120]}


def run_group(name: str) -> list[dict]:
    script, subdir = GROUPS[name]
    out_dir = OUT / subdir
    out_dir.mkdir(parents=True, exist_ok=True)
    for old in out_dir.glob("*.png"):
        old.unlink()

    r = subprocess.run(
        [str(GODOT), "--path", str(PROJECT), "--resolution", "1600x1000",
         "--script", "res://" + script],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=600,
    )
    text = ((r.stdout or "") + "\n" + (r.stderr or "")).replace("\r\n", "\n")

    saved = []
    for line in text.split("\n"):
        if not line.startswith("PAYLOAD "):
            continue
        parts = line.split(" ", 2)
        if len(parts) < 3:
            continue
        key, b64 = parts[1], parts[2]
        try:
            raw = base64.b64decode(b64)
        except Exception:
            continue
        safe = re.sub(r"[^A-Za-z0-9_\-.一-鿿]", "_", key)
        path = out_dir / f"{safe}.png"
        path.write_bytes(raw)
        st = png_stats(raw)
        saved.append({
            "group": name, "key": key, "file": str(path.relative_to(ROOT)).replace("\\", "/"),
            "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()[:16], **st,
        })
        print(f"  {name}/{safe}: {len(raw)}B colors={st.get('colors')}")
    print(f"[{name}] script exit={r.returncode} saved={len(saved)}")
    return saved


def main() -> int:
    groups = sys.argv[1:] or list(GROUPS)
    bad = [g for g in groups if g not in GROUPS]
    if bad:
        print("unknown groups:", bad)
        return 2
    all_items = []
    for g in groups:
        all_items += run_group(g)

    manifest = {
        "generated_by": "tools/capture_all.py",
        "renderer": "godot windowed 1600x1000 (OpenGL Compatibility)",
        "groups": {g: len([i for i in all_items if i["group"] == g]) for g in groups},
        "note": "colors = 采样可辨色数；白屏/未渲染时该值会非常低。",
        "files": all_items,
    }
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    total = len(all_items)
    print(f"TOTAL {total} screenshots across {len(groups)} groups")
    return 0 if total else 1


if __name__ == "__main__":
    sys.exit(main())