from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\comorbidity_probe.gd")
src = p.read_text(encoding="utf-8")
src = src.replace('var single := [{"id": "denial", "weight": 1.0, "role": "primary"}]',
                  'var single := [{"id": "hypervigilance", "weight": 1.0, "role": "primary"}]')
p.write_text(src, encoding="utf-8")
print("fixed test id")
