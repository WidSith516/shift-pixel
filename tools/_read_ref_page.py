import pathlib
import re

p = pathlib.Path(r"D:\shift-pixel\原始图片筛选确认.html")
s = p.read_text(encoding="utf-8", errors="replace")
# 提取所有可见文本块，找"维度"相关词
text = re.sub(r"<script.*?</script>", " ", s, flags=re.S)
text = re.sub(r"<style.*?</style>", " ", text, flags=re.S)
text = re.sub(r"<[^>]+>", "\n", text)
lines = [l.strip() for l in text.split("\n") if l.strip()]
print("lines", len(lines))
for l in lines:
    if any(k in l for k in ["维度", "色", "分形", "关系", "节点", "链路", "参考"]):
        print("-", l[:120])