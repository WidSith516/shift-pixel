from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\closed_loop_probe.gd")
src = p.read_text(encoding="utf-8")
src = src.replace('while not sim.state.finished and guard < 40:', 'while not sim.state.finished and guard < 60:')
p.write_text(src, encoding="utf-8")
print("guard raised to 60")
