from pathlib import Path

# 1) title_screen：长句 → 四个短标签 + 条形
p = Path(r"D:\shift-pixel\prototype\title_screen.gd")
s = p.read_text(encoding="utf-8")
old = '''	lines.append("[color=#8fa3a0]参数调整会改变四件事的分量：东西不够、人跟人起冲突、上面来查、还有谁在照看谁。[/color]")'''
new = '''	# 图形语言：四个压力维度用短标签 + 条形，不用长句解释
	lines.append("")
	lines.append("[color=#8fa3a0]压力权重[/color]")
	var pressure: Dictionary = narrator.get("params", {})
	for key in ["shortage_pressure", "conflict_pressure", "institution_pressure", "care_pressure"]:
		var v := float(pressure.get(key, 0.0))
		var bar := _bar(v)
		var label := {"shortage_pressure": "短缺", "conflict_pressure": "冲突", "institution_pressure": "上面", "care_pressure": "照料"}.get(key, key)
		lines.append("  %s %s %d%%" % [label, bar, int(v * 100.0)])'''
if old in s:
    s = s.replace(old, new, 1)
    # 加 _bar 辅助
    if "_bar(" not in s.split("func _kind_label")[0]:
        anchor = "func _on_enter() -> void:"
        helper = '''func _bar(v: float) -> String:
	var filled := int(round(clampf(v, 0.0, 1.0) * 10.0))
	return "[" + "#".repeat(filled) + "-".repeat(10 - filled) + "]"

'''
        s = s.replace(anchor, helper + anchor, 1)
    p.write_text(s, encoding="utf-8")
    print("title_screen graphic")
else:
    print("A NOT FOUND")

# 2) visual_lab：说明 → 图标化提示（保留最短必要词）
p2 = Path(r"D:\shift-pixel\prototype\visual_lab.gd")
s2 = p2.read_text(encoding="utf-8")
old2 = '''	var intro=Label.new();intro.text="拖动旋转/改变俯角 · 滚轮缩放。当前为模块化体素风建筑，不是可破坏体素地形。PBR贴图均为本项目程序生成，不采样聊天原图。";intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;col.add_child(intro)'''
new2 = '''	var intro=Label.new();intro.text="拖动旋转 · 滚轮缩放 · 模块化体素 · PBR 程序生成";intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;col.add_child(intro)'''
if old2 in s2:
    s2 = s2.replace(old2, new2, 1)
    p2.write_text(s2, encoding="utf-8")
    print("visual_lab shortened")
else:
    print("B NOT FOUND")

# 3) asset_gallery：长句 → 计数 + 短标签
p3 = Path(r"D:\shift-pixel\prototype\asset_gallery.gd")
s3 = p3.read_text(encoding="utf-8")
old3 = '''18张表情包、1个系统图标、1张私人码、3张游戏宣传图、4张文字截图已隔离。以下6张只供确认参考维度，不直接作游戏贴图。'''
new3 = '''已隔离 27 张 · 参考 6 张 · 不作贴图'''
if old3 in s3:
    s3 = s3.replace(old3, new3, 1)
    p3.write_text(s3, encoding="utf-8")
    print("asset_gallery shortened")
else:
    print("C NOT FOUND")
