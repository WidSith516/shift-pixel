from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\title_screen.gd")
s = p.read_text(encoding="utf-8")
s = s.replace("		var v := float(pressure.get(key, 0.0))", "		var v: float = float(pressure.get(key, 0.0))")
s = s.replace("		var bar := _bar(v)", "		var bar: String = _bar(v)")
s = s.replace('		var label := {"shortage_pressure": "短缺", "conflict_pressure": "冲突", "institution_pressure": "上面", "care_pressure": "照料"}.get(key, key)',
              '		var label_map: Dictionary = {"shortage_pressure": "短缺", "conflict_pressure": "冲突", "institution_pressure": "上面", "care_pressure": "照料"}\n		var label: String = str(label_map.get(key, key))')
p.write_text(s, encoding="utf-8")
print("typed")
