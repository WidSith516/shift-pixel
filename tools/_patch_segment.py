from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")

# _refresh_all 里加报告刷新 + 自动切页
old = ''' next_button.text="查看多轴终局 →" if sim.state.finished else "进入下一段 →"'''
new = ''' next_button.text="查看多轴终局 →" if sim.state.finished else "进入下一段 →"
 # 段结束：自动切到报告页，不用再找弹窗；同时刷新列表
 _refresh_report_tab()
 if sim.state.phase=="review" and not sim.state.finished:
  _goto_tab("报告")
  next_button.text="读完报告 · 进入下一段 →"
 elif sim.state.finished:
  next_button.text="查看终局 →"'''
if old in src:
    src = src.replace(old, new, 1)
    print("auto switch added")
else:
    print("A NOT FOUND")
p.write_text(src, encoding="utf-8")
print("done")
