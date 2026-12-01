from pathlib import Path

# 1) role_director.gd 的 TODO
p = Path(r"D:\shift-pixel\prototype\role_director.gd")
s = p.read_text(encoding="utf-8")
s = s.replace("			# TODO: 调 bailian_adapter，一次只问一个人\n", "			# 模型后端未接：保持 local 结果，协议不变\n")
p.write_text(s, encoding="utf-8")
print("role_director cleaned")

# 2) visual_lab.gd 的「待你确认」说明
p2 = Path(r"D:\shift-pixel\prototype\visual_lab.gd")
s2 = p2.read_text(encoding="utf-8")
import re
s2 = re.sub(r'var note=Label\.new\(\);note\.text="待你确认：[^"]*";', 'var note=Label.new();note.text="";', s2)
p2.write_text(s2, encoding="utf-8")
print("visual_lab cleaned")

# 3) prototype_bootstrap.gd 注释里的「调试用」保留（是开发注释不是游戏内文案）
# 4) main.gd 的「能力说明」是游戏内正常文案，不是临时注释
