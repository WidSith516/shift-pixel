from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_web_package.py")
src = p.read_text(encoding="utf-8")

old_mode = '''    mode_js = (
        "const __mode = new URLSearchParams(location.search).get('mode');\\n"
        "if (__mode === 'graybox') { GODOT_CONFIG.args = ['--room-graph-graybox']; }\\n"
        "document.title = (__mode === 'graybox' ? 'SHIFT graybox' : 'SHIFT v0.3');\\n"
    )
    html = html.replace("const GODOT_THREADS_ENABLED = false;", "const GODOT_THREADS_ENABLED = false;\\n" + mode_js)'''

new_mode = '''    mode_js = (
        "const __mode = new URLSearchParams(location.search).get('mode');\\n"
        "if (__mode === 'graybox') { GODOT_CONFIG.args = ['--room-graph-graybox']; }\\n"
        "document.title = (__mode === 'graybox' ? 'SHIFT · 双层PCG灰盒 / v3 分区组团' : 'SHIFT · 交班之后');\\n"
        "const __lbl = document.getElementById('activelabel');\\n"
        "if (__lbl) __lbl.textContent = (__mode === 'graybox' ? '当前：双层灰盒' : '当前：入局链');\\n"
    )
    html = html.replace("const GODOT_THREADS_ENABLED = false;", "const GODOT_THREADS_ENABLED = false;\\n" + mode_js)
    # 顶部导航必须每次构建都重新注入，否则会被模板覆盖掉。
    nav = (
        '<div id="topnav" style="position:fixed;top:0;left:0;right:0;z-index:99;'
        'background:rgba(11,20,26,.92);border-bottom:1px solid #3b565d;padding:6px 14px;'
        'font:13px sans-serif;color:#9bafad;display:flex;gap:18px;align-items:center">'
        '<b style="color:#a4c6a8">SHIFT</b>'
        '<a href="index.html" style="color:#7ec0c1;text-decoration:none">入局链</a>'
        '<a href="index.html?mode=graybox" style="color:#7ec0c1;text-decoration:none">双层灰盒</a>'
        '<a href="seed_inspector.html" style="color:#7ec0c1;text-decoration:none">Seed 检视器</a>'
        '<a href="guide.html" style="color:#d9b983;text-decoration:none">操作指引</a>'
        '<span id="activelabel" style="margin-left:auto;color:#e1e3d6"></span></div>'
        '<style>body{overflow:hidden}#canvas{position:fixed;top:32px!important;left:0;'
        'width:100%!important;height:calc(100% - 32px)!important}</style>'
    )
    html = html.replace("<body>", "<body>" + nav)'''

if old_mode not in src:
    print("OLD NOT FOUND")
else:
    src = src.replace(old_mode, new_mode)
    p.write_text(src, encoding="utf-8")
    print("patched")
import ast
ast.parse(p.read_text(encoding="utf-8"))
print("python syntax OK")
