from pathlib import Path
import re
h=Path(r"D:\shift-pixel\deliverables\Chinese-Jev-评估报告.html").read_text(encoding="utf-8",errors="replace")
h=re.sub(r'<script.*?</script>','',h,flags=re.S)
h=re.sub(r'<style.*?</style>','',h,flags=re.S)
txt=re.sub(r'<[^>]+>','\n',h)
txt=re.sub(r'\n{2,}','\n',txt)
i=txt.find('对 SHIFT 项目的具体建议', 3000)
Path(r"D:\shift-pixel\.tmp_jev2.txt").write_text(txt[i:i+2500] if i>0 else txt[:2500],encoding="utf-8")
print("written")
