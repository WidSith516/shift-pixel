from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_design_v2.py")
src = p.read_text(encoding="utf-8")
old = """<script>
const screens=[...document.querySelectorAll('.screen')];"""
new = """<script>
const SCREEN_ICONS = window.__ICONS__;
const SCREEN_TITLES = window.__TITLES__;
const screens=[...document.querySelectorAll('.screen')];"""
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("shell fixed")
else:
    print("ANCHOR NOT FOUND")
