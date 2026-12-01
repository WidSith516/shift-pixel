"""Assemble the final submission package (r3): Windows Chinese build, Chinese Web build,
the native-recorded demo video, documentation, evidence screenshots, checksums and zip.

Run:  python tools/package_final_r3.py
"""
from __future__ import annotations

import hashlib
import shutil
import zipfile
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
DEL = ROOT / "deliverables"
LOG = DEL / "log_phase2"
BASE = DEL / "耗竭线_提交包_最终_r3"
ZIP = DEL / "耗竭线_提交包_最终_20261201.zip"

WIN = DEL / "ExhaustionLine_CN_r3"
WEB = LOG / "dist_cn_font2"
VIDEO = LOG / "ExhaustionLine_实机演示_win.mp4"
SRT = LOG / "ExhaustionLine_实机演示_win.zh-CN.srt"
VIDEO_DOC = LOG / "演示视频说明_win.md"
DOCS = DEL / "提交资料包_最终"

SHOTS = {
    "本轮_Windows_01_主菜单.png": LOG / "win_menu_final.png",
    "本轮_Windows_02_本班次名单.png": LOG / "win_step4.png",
    "本轮_Windows_03_规划与引导.png": LOG / "win_step8.png",
    "本轮_Windows_04_执行阶段.png": LOG / "win_step10.png",
    "本轮_Web_01_主菜单中文.png": LOG / "web_cn_font2_menu.png",
    "本轮_Web_02_班次选择中文.png": LOG / "locale_verify_cn_fix" / "02_picker.png",
    "本轮_Web_03_简报中文.png": LOG / "locale_verify_cn_fix" / "03_selected_scenario.png",
}

README = """# 耗竭线 / EXHAUSTION LINE —— 提交包（r3，2026-12-01）

## 本轮结论

1. **Web 版中文已修复**：中文字体在导出包中加载失败的原因已定位——导出后的 PCK 会把 `res://fonts/*.ttf`
   重定向到 `.godot/imported/*.fontdata`，原先用 `FileAccess.file_exists()` 判断源文件是否存在，
   在 Web 导出中返回 false，字体链为空后回退到 SystemFont；浏览器没有系统字体，于是整屏中文变成方块。
   现改为 `ResourceLoader.exists()` + 资源加载（并保留原始字节兜底、`ThemeDB.fallback_font` 全局兜底）。
   浏览器实测日志：`FONT_CHAIN_PRIMARY path=res://fonts/NotoSansSC-Regular.ttf via=resource cjk=true`。
2. **演示视频改为 Windows 实机录制**：Godot Movie Maker 逐帧录制 + 脚本化输入回放，
   1280×720 / 30fps / 93 秒，全程中文界面，无桌面弹窗干扰。
3. 未向 EvoMeme 推送/发布，等待明确指示。

## 目录

| 目录 | 内容 |
| --- | --- |
| 01_可玩_Windows_中文 | ExhaustionLine.exe + ExhaustionLine.pck（双击即玩；`-- --locale-zh` 强制中文） |
| 02_可玩_Web_中文 | Godot Web 导出（index.html + payload），需本地 HTTP 服务打开 |
| 03_演示视频 | ExhaustionLine_实机演示_win.mp4（93 秒）+ 中文字幕 + 演示视频说明 |
| 04_文档 | 作品说明与上架简介、AI 使用声明表、开发日志、Web 中文修复说明 |
| 05_证据截图 | Windows 实机各界面 + Web 中文界面截图 |

## 运行

- Windows：解压后双击 `01_可玩_Windows_中文/ExhaustionLine.exe`。
- Web：在 `02_可玩_Web_中文` 目录执行 `python -m http.server 8080`，浏览器打开 `http://127.0.0.1:8080/`。
  默认简体中文，右上角「简体中文 / English」可切换。

## 本轮改动文件

- `prototype/ui_theme.gd`：字体可用性判断改为 ResourceLoader 优先；`ThemeDB.fallback_font` 兜底；加载日志。
- `prototype/prototype_bootstrap.gd`：新增 `--demo-record` 自动演示钩子。
- `prototype/demo_autopilot.gd`：录制用脚本化输入时间轴（新增）。
- `tools/build_evomeme_dist.py`：构建 Web 包（参数 `--locale-zh`）。
- `tools/win_game.py`、`tools/win_post_click.py`、`tools/record_submission_demo_cn.js`：录制辅助工具（新增）。

## 文件指纹

见 `SHA256SUMS.txt`。
"""

WEB_README = """# Web 中文可玩包

双击 index.html 无法运行（浏览器安全限制），必须用本地 HTTP 服务：

    cd 本目录
    python -m http.server 8080

浏览器打开 http://127.0.0.1:8080/ 。默认简体中文（`--locale-zh`）；界面右上角可切换简体中文 / English。

构建：Godot 4.7.2 标准版 Web 导出；资源为 index.pck.payload（gzip）+ index.wasm.payload。
部署静态站点时，请给 `*.payload` 设置 `Content-Encoding: gzip`，或保留构建内置的 fetch 适配层。
"""

WIN_README = """# Windows 中文可玩版

双击 ExhaustionLine.exe 即玩（默认中文）。若需强制语言：

    ExhaustionLine.exe -- --locale-zh
    ExhaustionLine.exe -- --locale-en

无需安装；ExhaustionLine.pck 必须与 exe 放在同一目录。
"""


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest().upper()


def main() -> int:
    if BASE.exists():
        raise SystemExit(f"package dir exists: {BASE}")
    if ZIP.exists():
        raise SystemExit(f"zip exists: {ZIP}")
    for path in (VIDEO, SRT, WIN / "ExhaustionLine.exe", WEB / "index.html"):
        if not path.exists():
            raise SystemExit(f"missing input: {path}")

    dirs = {
        "win": BASE / "01_可玩_Windows_中文",
        "web": BASE / "02_可玩_Web_中文",
        "video": BASE / "03_演示视频",
        "docs": BASE / "04_文档",
        "shots": BASE / "05_证据截图",
    }
    for path in dirs.values():
        path.mkdir(parents=True)

    for name in ("ExhaustionLine.exe", "ExhaustionLine.pck"):
        shutil.copy2(WIN / name, dirs["win"] / name)
    (dirs["win"] / "运行说明.md").write_text(WIN_README, encoding="utf-8")

    for path in WEB.iterdir():
        if path.is_file():
            shutil.copy2(path, dirs["web"] / path.name)
    (dirs["web"] / "运行说明_README.md").write_text(WEB_README, encoding="utf-8")

    shutil.copy2(VIDEO, dirs["video"] / VIDEO.name)
    shutil.copy2(SRT, dirs["video"] / SRT.name)
    shutil.copy2(VIDEO_DOC, dirs["video"] / "演示视频说明.md")

    for name in ("01_作品说明与上架简介.md", "02_AI使用声明表.md", "03_开发日志与关键迭代.md"):
        shutil.copy2(DOCS / name, dirs["docs"] / name)
    (dirs["docs"] / "05_Web中文修复说明.md").write_text(
        "# Web 中文渲染修复说明\n\n"
        "## 现象\n\nWeb 导出后界面中文全部显示为方块（豆腐块），Windows 版正常。\n\n"
        "## 根因\n\n"
        "`prototype/ui_theme.gd` 的 `load_font()` 用 `FileAccess.file_exists(path)` 判断字体是否存在。\n"
        "导出后的 PCK 会把源文件重定向到 `.godot/imported/*.fontdata`（remap），"
        "`FileAccess.file_exists(\"res://fonts/NotoSansSC-Regular.ttf\")` 在导出包/Web 中返回 false：\n"
        "字体链为空 → 回退到 `SystemFont` → 浏览器没有系统字体 → 全部渲染 .notdef（方块）。\n"
        "Windows 桌面有雅黑等系统字体，所以同一份代码在 Windows 上看起来正常，问题被掩盖。\n\n"
        "## 修复\n\n"
        "1. 可见性判断改为 `ResourceLoader.exists(path) or FileAccess.file_exists(path)`；\n"
        "2. 优先 `ResourceLoader.load()`（走 remap 后的导入资源），失败再用原始字节构造 `FontFile`；\n"
        "3. `ThemeDB.fallback_font` 指向加载到的 CJK 字体，作为默认控件兜底；\n"
        "4. 加入一次性日志 `FONT_CHAIN_PRIMARY path=... via=... cjk=...` 便于回归。\n\n"
        "## 验证\n\n"
        "- 浏览器控制台：`FONT_CHAIN_PRIMARY path=res://fonts/NotoSansSC-Regular.ttf via=resource cjk=true`\n"
        "- Web 截图：主菜单、班次选择、简报均为中文（见 05_证据截图/本轮_Web_*）\n"
        "- 本机 Windows 与 Web 表现一致，19 项本地化回归与 11 项菜单回归通过。\n",
        encoding="utf-8",
    )

    for name, src in SHOTS.items():
        if src.exists():
            shutil.copy2(src, dirs["shots"] / name)

    (BASE / "README_提交说明.md").write_text(README, encoding="utf-8")

    lines = []
    for path in sorted(BASE.rglob("*")):
        if path.is_file() and path.name != "SHA256SUMS.txt":
            lines.append(f"{sha256(path)}  {path.relative_to(BASE).as_posix()}")
    (BASE / "SHA256SUMS.txt").write_text("\r\n".join(lines) + "\r\n", encoding="utf-8")

    with zipfile.ZipFile(ZIP, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for path in sorted(BASE.rglob("*")):
            if path.is_file():
                archive.write(path, path.relative_to(DEL).as_posix())

    total = sum(p.stat().st_size for p in BASE.rglob("*") if p.is_file())
    print(f"PACKAGE={BASE}")
    print(f"ZIP={ZIP} BYTES={ZIP.stat().st_size}")
    print(f"FILES={sum(1 for p in BASE.rglob('*') if p.is_file())} RAW_BYTES={total}")
    print(f"SHA256={sha256(ZIP)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
