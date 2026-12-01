from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\comorbidity.gd")
src = p.read_text(encoding="utf-8")
src = src.replace('var conditions: Dictionary = {}', 'static var conditions: Dictionary = {}')
src = src.replace('func setup() -> void:', 'static func setup() -> void:')
src = src.replace('func all_ids() -> Array:', 'static func all_ids() -> Array:')
p.write_text(src, encoding="utf-8")
print("static fixed")
