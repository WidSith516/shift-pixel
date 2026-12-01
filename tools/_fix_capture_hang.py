import pathlib
import re

root = pathlib.Path(r"D:\shift-pixel\prototype\tests")
targets = ["ui_tabs_render.gd", "entry_capture.gd", "full_demo_render.gd",
           "main_capture.gd", "avatar_render.gd", "ui_capture.gd", "visual_capture.gd"]

changed = []
for name in targets:
    p = root / name
    if not p.exists():
        continue
    s = p.read_text(encoding="utf-8")
    before = s
    # frame_post_draw 在窗口被遮挡/最小化时可能永不触发，导致截图脚本挂死。
    # 截一张图等两帧就够，改用 process_frame。
    s = s.replace("await RenderingServer.frame_post_draw", "await process_frame\n\tawait process_frame")
    s = re.sub(r"(await process_frame\n\tawait process_frame)\n(\t*)await process_frame\n\tawait process_frame",
               r"\1", s)
    if s != before:
        p.write_text(s, encoding="utf-8")
        changed.append(name)
print("patched:", changed)