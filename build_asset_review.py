from pathlib import Path
from PIL import Image, ImageOps, ImageDraw, ImageFont
import csv, json, re, html

root = Path(r"D:\shift-pixel")
assets = root / "mht_assets"
proto_data = root / "prototype" / "data"
manifest = {}
with (assets / "manifest.tsv").open(encoding="utf-8") as f:
    for row in csv.DictReader(f, delimiter="\t"):
        manifest[row["file"]] = row

# Human-facing context comes from the already generated transcript/provenance index.
provenance = (root / "图片素材溯源.md").read_text(encoding="utf-8", errors="replace")
context_by_file = {}
for block in re.split(r"(?=^## IMG-\d+)", provenance, flags=re.M):
    m = re.search(r"- 文件：\[原附件\]\(mht_assets/([^\)]+)\)", block)
    if not m:
        continue
    text = re.search(r"首次出现的邻近文字：\n\n```text\n(.*?)\n```", block, flags=re.S)
    context_by_file[m.group(1)] = (text.group(1).strip() if text else "")

# Conservative triage: anything animated is excluded by default until a human visually confirms it.
# Large static images are candidate references, never automatically imported into the game.
items = []
for file_name, row in manifest.items():
    path = assets / file_name
    try:
        im = Image.open(path)
        frames = getattr(im, "n_frames", 1)
        width, height = im.width, im.height
        animated = frames > 1 or row["mime"] == "image/gif"
    except Exception as exc:
        items.append({"file": file_name, "status": "exclude_default", "reason": f"decode error: {exc}"})
        continue
    max_dim = max(width, height)
    if animated:
        status = "exclude_default"
        reason = "animated attachment / sticker-like candidate; do not use in prototype until user visually confirms"
    elif max_dim <= 160:
        status = "exclude_default"
        reason = "tiny attachment; likely avatar, icon, or chat reaction rather than authored game reference"
    elif max_dim >= 500:
        status = "candidate_reference"
        reason = "large static image; candidate for moodboard/diagram/reference only after visual and rights review"
    else:
        status = "review_context"
        reason = "static medium image; inspect manually before assigning any design role"
    items.append({
        "file": file_name, "source_reference": row["source_reference"], "mime": row["mime"],
        "bytes": int(row["bytes"]), "width": width, "height": height, "frames": frames,
        "status": status, "reason": reason, "context": context_by_file.get(file_name, "")
    })

# Explicitly record the missing source image found in the MHT.
items.append({
    "file": "(missing) 75F7A848-00A5-4b73-80DD-2C4C325B8090.dat",
    "source_reference": "{75F7A848-00A5-4b73-80DD-2C4C325B8090}.dat",
    "status": "missing", "reason": "referenced in chat but not embedded in MHT; do not infer its visual content",
    "context": context_by_file.get("75F7A848-00A5-4b73-80DD-2C4C325B8090.dat", "")
})
items.sort(key=lambda x: x["file"])
(proto_data / "asset_review.json").write_text(json.dumps(items, ensure_ascii=False, indent=2), encoding="utf-8")

# Create a review contact sheet with labels. It is deliberately a review artifact, not game input.
tiles = []
for item in items:
    path = assets / item["file"]
    if not path.is_file():
        continue
    try:
        im = Image.open(path).convert("RGB")
        im.thumbnail((240, 160))
        tile = Image.new("RGB", (280, 235), "#f6f4ef")
        tile.paste(im, ((280-im.width)//2, 6+(160-im.height)//2))
        draw = ImageDraw.Draw(tile)
        color = {"exclude_default":"#a14b45", "candidate_reference":"#31736b", "review_context":"#9b6d33"}.get(item["status"], "#555555")
        draw.rectangle((0, 0, 279, 4), fill=color)
        draw.text((8, 174), item["file"][:34], fill="#222222")
        draw.text((8, 190), f"{item.get('width','?')}×{item.get('height','?')}  frames={item.get('frames','?')}", fill="#555555")
        draw.text((8, 206), item["status"], fill=color)
        tiles.append(tile)
    except Exception:
        pass
cols = 4
rows = (len(tiles)+cols-1)//cols
sheet = Image.new("RGB", (cols*280, max(1,rows)*235), "#d9d5ca")
for i, tile in enumerate(tiles):
    sheet.paste(tile, ((i%cols)*280, (i//cols)*235))
sheet.save(assets / "asset_review_contact_sheet.jpg", quality=90)

cards = []
for item in items:
    file_name = item["file"]
    if item["status"] == "missing":
        image_html = "<div class='missing'>附件缺失，不能推测</div>"
        link_html = ""
    else:
        safe = html.escape(file_name)
        image_html = f"<img loading='lazy' src='mht_assets/{safe}' alt='{safe}'>"
        link_html = f"<a href='mht_assets/{safe}' target='_blank'>打开原图</a>"
    context = html.escape(item.get("context", "").replace("\n", " / ")[:500])
    dims = f"{item.get('width','?')}×{item.get('height','?')} · frames={item.get('frames','?')} · {item.get('mime','')}"
    cards.append(f"""
    <article class='card {item['status']}' data-status='{item['status']}'>
      <div class='stripe'></div><h2>{html.escape(file_name)}</h2>
      <p class='meta'>{html.escape(dims)}</p>{image_html}
      <p><b>当前建议：</b>{html.escape(item.get('reason',''))}</p>
      <p><b>聊天上下文：</b>{context or '未提取到邻近文字'}</p><p>{link_html}</p>
      <label>人工确认：<select data-file='{html.escape(file_name)}'><option>待确认</option><option>排除：表情包/贴纸</option><option>保留：构图/材质参考</option><option>保留：图谱/界面参考</option><option>保留：体素/空间参考</option><option>仅作色彩/气氛参考</option></select></label>
    </article>""")

html_doc = f"""<!doctype html><html lang='zh-CN'><meta charset='utf-8'><title>SHIFT 原始图片筛选与目视确认</title>
<style>
body{{font:15px/1.55 system-ui,'Microsoft YaHei',sans-serif;background:#111820;color:#e5ded2;margin:0;padding:24px}}h1{{margin:0 0 8px}}p.lead{{max-width:1000px;color:#b8c1c0}}.toolbar{{position:sticky;top:0;background:#17212a;padding:12px;border:1px solid #33434b;z-index:3}}button{{background:#273741;color:#eee1d3;border:1px solid #66837e;border-radius:5px;padding:7px 12px;margin-right:6px;cursor:pointer}}.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(330px,1fr));gap:16px;margin-top:18px}}.card{{background:#1a252d;border:1px solid #344550;border-radius:8px;padding:12px;position:relative}}.card.exclude_default{{border-color:#8f4b46}}.card.candidate_reference{{border-color:#4b9287}}.card.review_context{{border-color:#a47b45}}.stripe{{height:5px;background:#777;border-radius:4px;margin:-12px -12px 10px}}.exclude_default .stripe{{background:#a14b45}}.candidate_reference .stripe{{background:#31736b}}.review_context .stripe{{background:#9b6d33}}h2{{font-size:14px;word-break:break-all;margin:0}}.meta{{color:#9eacad;font-size:12px}}img{{display:block;width:100%;height:200px;object-fit:contain;background:#0e1419;border:1px solid #30404a}}.missing{{height:200px;display:grid;place-items:center;background:#2c2523;color:#d18b7d}}select{{width:100%;margin-top:4px;background:#202d36;color:#eee;border:1px solid #49615f;padding:6px}}
</style><body><h1>SHIFT / MHT 图片筛选与目视确认</h1><p class='lead'>这份页面把聊天附件分成“默认排除”“候选参考”“需人工复核”。动画 GIF、小尺寸图片和聊天反应图默认不进入游戏资产；大型静态图也只作为候选，不自动复刻、不自动导入。请你逐张目视确认，尤其是候选参考项。</p>
<div class='toolbar'><button onclick="filter('all')">全部</button><button onclick="filter('exclude_default')">默认排除</button><button onclick="filter('candidate_reference')">候选参考</button><button onclick="filter('review_context')">需复核</button><button onclick="filter('missing')">缺失</button><span id='count'></span></div>
<section class='grid'>{''.join(cards)}</section>
<script>function filter(s){{let n=0;document.querySelectorAll('.card').forEach(c=>{{let yes=s==='all'||c.dataset.status===s;c.style.display=yes?'block':'none';if(yes)n++}});document.querySelector('#count').textContent='  显示 '+n+' 项';}}filter('all');</script></body></html>"""
(root / "原始图片筛选确认.html").write_text(html_doc, encoding="utf-8")
print(f"items={len(items)} assets={len(items)-1} missing=1 contact_sheet={assets/'asset_review_contact_sheet.jpg'} review={root/'原始图片筛选确认.html'}")
