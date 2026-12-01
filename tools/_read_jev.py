from pathlib import Path
import re
h=Path(r"D:\shift-pixel\deliverables\Chinese-Jev-评估报告.html").read_text(encoding="utf-8",errors="replace")
# 去掉 script/style，提取正文
h=re.sub(r'<script.*?</script>','',h,flags=re.S)
h=re.sub(r'<style.*?</style>','',h,flags=re.S)
txt=re.sub(r'<[^>]+>','\n',h)
txt=re.sub(r'\n{2,}','\n',txt)
Path(r"D:\shift-pixel\.tmp_jev.txt").write_text(txt,encoding="utf-8")
print("chars:",len(txt))
