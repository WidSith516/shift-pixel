from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\comorbidity.gd")
src = p.read_text(encoding="utf-8")
# 不加 setup 也能用：merged_defense_weights 内部自动加载
old = '''static func merged_defense_weights(combo: Array) -> Dictionary:
	var out: Dictionary = {}'''
new = '''static func merged_defense_weights(combo: Array) -> Dictionary:
	if conditions.is_empty():
		setup()
	var out: Dictionary = {}'''
if old in src:
    src = src.replace(old, new, 1)
    print("auto-setup added")
else:
    print("NOT FOUND")
# merged_observable 和 merged_needs 也要
src2 = src.replace('static func merged_observable(combo: Array) -> Array:\n\tvar out: Array = []',
                   'static func merged_observable(combo: Array) -> Array:\n\tif conditions.is_empty():\n\t\tsetup()\n\tvar out: Array = []')
src2 = src2.replace('static func merged_needs(combo: Array) -> Dictionary:\n\tvar needs: Array = []',
                    'static func merged_needs(combo: Array) -> Dictionary:\n\tif conditions.is_empty():\n\t\tsetup()\n\tvar needs: Array = []')
p.write_text(src2, encoding="utf-8")
print("done")
