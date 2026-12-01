from pathlib import Path
import re
out = []
for f in ["game_shell.gd","title_screen.gd","visual_lab.gd","asset_gallery.gd","main.gd"]:
    p = Path(r"D:\shift-pixel\prototype")/f
    src = p.read_text(encoding="utf-8", errors="replace")
    for i, line in enumerate(src.split("\n"), 1):
        for m in re.finditer(r'"([^"\\]{60,})"', line):
            t = m.group(1)
            if any('\u4e00' <= c <= '\u9fff' for c in t):
                out.append(f"=== {f}:{i} ===\n{t}\n")
Path(r"D:\shift-pixel\.tmp_long.txt").write_text("\n".join(out), encoding="utf-8")
print("wrote", len(out), "entries")
