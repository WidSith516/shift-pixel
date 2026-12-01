from pathlib import Path
import re
p=Path(r'D:\shift-pixel\deliverables\SHIFT_第二阶段UI_离线交互原型.html')
s=p.read_text(encoding='utf-8')
s=s.replace("onclick=\"document.getElementById('cluster').style.transform='rotateX(58deg) rotateZ(-48deg)'\x1b\"", "onclick=\"document.getElementById('cluster').style.transform='rotateX(25deg) rotateZ(0deg)'\"")
# Validate exact dynamic program blocks that are prone to accidental delimiter errors.
assert '\x1b' not in s
assert "rotateX(25deg) rotateZ(0deg)" in s
p.write_text(s,encoding='utf-8')
blocks=re.findall(r'<script>(.*?)</script>',s,re.S)
assert len(blocks)==1
Path(r'D:\shift-pixel\prototype\ui_mock_v3_check.js').write_text(blocks[0],encoding='utf-8')
print('Wrote extracted JavaScript for syntax validation:',len(blocks[0]))
