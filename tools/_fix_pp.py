from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\psyche_panel_probe.gd")
src = p.read_text(encoding="utf-8")
src = src.replace('	var before := panel._talk_rt.text.length()', '	var before: int = panel._talk_rt.text.length()')
src = src.replace('	var before2 := panel._talk_rt.text.length()', '	var before2: int = panel._talk_rt.text.length()')
src = src.replace('	var text := panel._obs_rt.text + panel._talk_rt.text + panel._status_label.text', '	var text: String = panel._obs_rt.text + panel._talk_rt.text + panel._status_label.text')
p.write_text(src, encoding="utf-8")
print("fixed")
