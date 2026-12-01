from pathlib import Path
from lxml import html
from html import escape
import csv
import re

root = Path(r'D:\shift-pixel')
source = Path(r'C:\Users\admin\Downloads\LOBO(1771623928).mht')
raw = source.read_bytes()
start = raw.find(b'<html')
end = raw.find(b'</html>', start) + len(b'</html>')
doc = html.fromstring(raw[start:end].decode('utf-8', errors='replace'))
assets = root / 'mht_assets'
with (assets / 'manifest.tsv').open(encoding='utf-8', newline='') as f:
    manifest = {row['source_reference']: row for row in csv.DictReader(f, delimiter='\t')}
messages = []
for tr in doc.xpath('//tr'):
    td = tr.find('td')
    if td is None:
        continue
    divs = td.findall('div')
    if len(divs) < 2:
        continue
    header = ' '.join(divs[0].itertext()).strip()
    if not re.search(r'\d{2}:\d{2}:\d{2}', header):
        continue
    body = divs[1]
    for br in body.xpath('.//br'):
        br.tail = '\n' + (br.tail or '')
    text = ''.join(body.itertext()).strip()
    refs = body.xpath('.//img/@src')
    messages.append((header, text, refs))
text_lines = ['# 聊天文字与图片引用转录', '', '来源：用户提供的 MHT；自动提取，未修正原文措辞。', '']
for header, text, refs in messages:
    text_lines.extend([f'## {header}', '', text, ''])
    for ref in refs:
        item = manifest.get(ref)
        text_lines.append(f'- 图片引用：{ref}' + (f" → [原附件](mht_assets/{item['file']})" if item else '（导出文件未包含对应附件）'))
    if refs:
        text_lines.append('')
(root / '聊天转录.md').write_text('\n'.join(text_lines), encoding='utf-8')
used = {}
for i, (header, text, refs) in enumerate(messages):
    for ref in refs:
        used.setdefault(ref, []).append(i)
lines = ['# 图片素材溯源目录', '', '状态：文件已提取；图像内容尚未视觉审阅。以下用途仅由聊天上下文定位，不构成图像识别或使用授权。', '', f'独立图片引用：{len(used)}；嵌入附件：{len(manifest)}。', '']
page = ['<!doctype html><html lang="zh-CN"><meta charset="utf-8"><title>聊天图片溯源目录</title><style>body{font:16px/1.6 sans-serif;max-width:1000px;margin:40px auto;padding:0 20px;background:#f5f5f2;color:#222}article{background:white;padding:24px;margin:24px 0;border:1px solid #ddd}img{max-width:100%;max-height:650px;object-fit:contain}small{color:#555}pre{white-space:pre-wrap}</style><h1>聊天图片溯源目录</h1><p>图片按首次发送顺序排列。未完成视觉审阅；文字为原聊天上下文，素材可用性与授权待确认。</p>']
missing = []
for num, (ref, indices) in enumerate(used.items(), 1):
    item = manifest.get(ref)
    label = f'IMG-{num:03d}'
    lines.extend([f'## {label}', '', f'- 原始引用：`{ref}`', f'- 发送记录：' + '；'.join(messages[i][0] for i in indices)])
    page.append(f'<article id="{label}"><h2>{label}</h2><small>{escape(ref)}</small>')
    if item:
        lines.append(f"- 文件：[原附件](mht_assets/{item['file']})")
        page.append(f'<p><a href="mht_assets/{escape(item["file"])}">打开原附件</a></p><img loading="lazy" src="mht_assets/{escape(item["file"])}">')
    else:
        lines.append('- 状态：MHT 内未找到对应附件；不能假定图片内容。')
        page.append('<p>导出文件未包含对应附件。</p>')
        missing.append(ref)
    i = indices[0]
    context = '\n'.join(f'{h}\n{t}' for h, t, rs in messages[max(0,i-1):min(len(messages),i+3)])
    lines.extend(['', '首次出现的邻近文字：', '', '```text', context, '```', ''])
    page.append(f'<h3>首次出现的邻近文字</h3><pre>{escape(context)}</pre></article>')
page.append('</html>')
(root / '图片素材溯源.md').write_text('\n'.join(lines), encoding='utf-8')
(root / '图片素材溯源.html').write_text('\n'.join(page), encoding='utf-8')
print(f'messages={len(messages)} unique_image_references={len(used)} embedded_attachments={len(manifest)} missing={len(missing)}')
print('Missing references: ' + ', '.join(missing))
assert all((assets / v['file']).is_file() for v in manifest.values())
assert len(messages) > 200
