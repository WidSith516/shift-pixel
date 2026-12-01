from pathlib import Path
from PIL import Image, ImageDraw
import csv, json, html, re

root=Path(r"D:\shift-pixel")
assets=root/"mht_assets"
data=root/"prototype"/"data"
manifest={r["file"]:r for r in csv.DictReader((assets/"manifest.tsv").open(encoding="utf-8"),delimiter="\t")}
prov=(root/"图片素材溯源.md").read_text(encoding="utf-8",errors="replace")
contexts={}
for block in re.split(r"(?=^## IMG-\d+)",prov,flags=re.M):
    m=re.search(r"- 文件：\[原附件\]\(mht_assets/([^\)]+)\)",block)
    if m:
        t=re.search(r"首次出现的邻近文字：\n\n```text\n(.*?)\n```",block,flags=re.S)
        contexts[m.group(1)]=(t.group(1).strip() if t else "")

# Manual triage from the 33-item labeled contact sheet. Descriptions remain deliberately conservative.
memes={"1EE5EFE7-B667-4e5d-8DEF-3F3438AB4479.jpg","1F4C53AC-04F7-4cf1-BF87-BBEAEDCEB1A6.gif","3A3D0711-67AE-410c-AC7C-71A1079F71C9.gif","418EEA41-D448-40c9-986E-D5FB2F4F515D.gif","54D47AC0-4BCD-4619-996F-E7C5678162E5.jpg","599B99DB-897C-4a66-9D1E-157CC343AD3F.gif","5F3A8C72-46D6-4a17-AD47-8FED10D69B78.gif","6BCB9933-D25D-4539-8252-B8BD10D2C805.gif","78F24A19-1498-463c-9FA2-63D94557A082.jpg","86B012D5-427E-4cf0-A39A-02F995AFFD19.gif","8F2C40CF-FEAE-4885-9679-950BE38D645F.gif","95115C0B-2E0A-4aff-A7EC-A689C8FC1B47.gif","B7ECF608-8EC6-40aa-A04D-176E7AEB2DB6.jpg","BFF3FFF0-F9A4-44bf-82F8-41DDBD2AD309.png","C85610B2-E4E2-4f8f-8795-305634BFAA51.gif","E8390F21-18D2-4bc0-B156-FB0C286D24E0.gif","F3D886C6-C444-41d2-A6BC-6DD40C430C3B.gif","FFB38947-B595-4b48-99D8-3E7E79E77A77.gif","108DB0CF-1DC0-4523-B15F-7EB8B40BAA33.jpg"}
private={"6BEC7AB5-2D57-4609-B7B6-60E8A4F719C2.jpg"}
copyright={"1CD56A62-460C-4e32-BE8E-2F3E19E304C2.jpg","6D29EF1A-410A-4e8b-9C23-051BA269B816.jpg","9FDA0588-C9D3-4c91-82D8-6366642CFABB.jpg"}
textonly={"98B95F2B-0FCA-4af1-BD86-E0C691B82DA9.png","FDF0AA84-6D17-4958-8D0F-B8C3C96B1C1E.png","D3330ADB-2F02-4587-9085-35337060379E.png","DFA488F9-CEE8-474f-BD03-8A252240B052.png"}
candidates={
"01DCC056-8CCD-4ee7-99D7-9AAF1E00179D.jpg":("R01 分层特征网络 / 图谱参考","已目视：三层特征节点与相关连线。仅提取层级、分组和连线可读性；不能当作本作心理状态的科学模型。"),
"300A8967-B154-4414-B11E-EFFEDDF341F4.jpg":("R02 行为序列 / 轨迹对照","已目视：四格黑白人物行走照片与右侧轨迹图并置。适合参考‘段末切片—时间线’对照阅读，不导入照片或水印。"),
"37D9AFDD-3066-4ffa-BF9F-04EFD8A27091.jpg":("R03 理论图式 / 理论阅读参考","已目视：带 Jouissance、Castration、Signifiant、Voix 等标记的理论图式。仅作理论讨论与构图语法参考，不直接模拟或诊断人物。"),
"45EEE1A7-7FA3-4a31-8899-CE6DBB570ADD.jpg":("R04 灰阶像素人像 / 肖像侧写参考","已目视：黑白像素化人物肖像，不是建筑或体素空间。可参考轮廓破碎、阶调和像素化压缩感；不作空间布局或可复制角色资产。"),
"B16741EB-81B0-4585-AA50-0A60305EF306.jpg":("R05 情绪色相 / 群落图","已目视：标有情绪词的彩色散点群落。可提取‘有图例的情绪族连续色域’，不照抄数据分布，不将颜色等同临床诊断。"),
"FF08CFF9-8D25-47f1-AEF4-25C217FBBDB9.jpg":("R06 数字肖像 / 侧写视觉","已目视：明暗两版的模糊肖像、坐标、线网与局部裁片概念图。不是已实现的控制界面；适合参考侧写‘被观看/被遮蔽’层次与克制灰阶。")}
memes.discard("BFF3FFF0-F9A4-44bf-82F8-41DDBD2AD309.png")
records=[]
for fn,row in manifest.items():
    p=assets/fn
    if fn in memes:
        cat="排除：表情包/反应图";code="exclude_meme";desc="识别为聊天表情、贴纸、吉祥物或反应图。不会进入游戏资产、材质库或风格参考。"
    elif fn == "BFF3FFF0-F9A4-44bf-82F8-41DDBD2AD309.png":
        cat="排除：聊天系统图标";code="exclude_ui";desc="16像素文件接收/状态图标，不是美术参考。"
    elif fn in private:
        cat="排除：私人二维码/会议信息";code="exclude_private";desc="图像包含私人会议信息/二维码。审阅页已隐藏原图，不复制到游戏或公共审阅包。"
    elif fn in copyright:
        cat="排除可复用资产：版权风格参照";code="copyright_inspiration_only";desc="第三方游戏宣传图。只作为‘高压机构/成人基调’讨论背景；原图、构图、角色和标志均不导入、不复刻。"
    elif fn in textonly:
        cat="文本/规则参考，不作美术资产";code="text_reference";desc="截图主要含活动/理论/角色框架文字；请在GDD文字中引用经核实内容，不把截图作为游戏贴图。"
    elif fn in candidates:
        cat="候选：需用户目视确认";code="candidate_review";desc=candidates[fn][1]
    else:
        cat="暂不使用：语境不足";code="exclude_context";desc="内容与游戏素材关系尚未确认，暂不导入。"
    try:
        from PIL import Image
        im=Image.open(p); w,h=im.size; frames=getattr(im,"n_frames",1)
    except Exception:
        w=h=frames=0
    records.append({"file":fn,"source_id":Path(fn).stem,"source_reference":row["source_reference"],"width":w,"height":h,"frames":frames,"bytes":int(row["bytes"]),"classification":cat,"code":code,"description":desc,"candidate_type":candidates.get(fn,("", ""))[0],"context":contexts.get(fn,""),"approved_by_user":False,"use_in_game":False})
records.sort(key=lambda r:r["file"])
(data/"asset_review.json").write_text(json.dumps(records,ensure_ascii=False,indent=2),encoding="utf-8")

# Contact sheet includes no private QR. Triage labels are sourced from manual visual review.
tiles=[]
for r in records:
    if r["code"]=="exclude_private": continue
    im=Image.open(assets/r["file"]).convert("RGB");im.thumbnail((250,160))
    tile=Image.new("RGB",(280,220),"#f4f1e9");tile.paste(im,((280-im.width)//2,6+(160-im.height)//2))
    draw=ImageDraw.Draw(tile)
    color="#33786d" if r["code"]=="candidate_review" else ("#a34c42" if r["code"]=="exclude_meme" else "#9a7536")
    draw.rectangle((0,0,279,4),fill=color)
    draw.text((8,173),r["file"][:37],fill="#222")
    draw.text((8,190),f"{r['width']}×{r['height']} · {r['frames']}帧",fill="#555")
    draw.text((8,204),r["classification"][:24],fill=color)
    tiles.append(tile)
cols=4;rows=(len(tiles)+cols-1)//cols
sheet=Image.new("RGB",(cols*280,rows*220),"#d8d3c9")
for i,t in enumerate(tiles):sheet.paste(t,((i%cols)*280,(i//cols)*220))
sheet.save(assets/"curated_review_sheet.jpg",quality=90)

cards=[]
for r in records:
    if r["code"]=="exclude_private":
        image="<div class='masked'>二维码/会议信息已隐藏</div>";link=""
    else:
        safe=html.escape(r['file']);image=f"<img loading='lazy' src='mht_assets/{safe}'>";link=f"<a href='mht_assets/{safe}' target='_blank'>查看用户提供原图</a>"
    context=html.escape(r['context'].replace('\n',' / ')[:420] or "暂无摘录")
    candidates_html=""
    if r['code']=="candidate_review":
        candidates_html="<div class='vote'><label>请你确认设计用法：<select><option>待用户确认，不导入游戏</option><option>保留为图谱/关系信息架构参考</option><option>保留为色彩与材质参考</option><option>保留为空间构图参考</option><option>仍排除</option></select></label><textarea placeholder='请写：保留/排除 + 哪个部分有用（例如配色、图谱层级、墙面材质），避免整图照搬'></textarea></div>"
    cards.append(f"<article class='{r['code']}'><b>{html.escape(r['file'])}</b><p class='badge'>{html.escape(r['classification'])} · {r['width']}×{r['height']} · {r['frames']}帧</p>{image}<p>{html.escape(r['description'])}</p><details><summary>查看发送语境</summary><p>{context}</p></details><p>{link}</p>{candidates_html}</article>")

page=f"""<!doctype html><html lang='zh-CN'><meta charset='utf-8'><title>SHIFT 原始图像人工筛选与设计确认</title><style>
body{{margin:0;background:#101820;color:#e5e0d5;font:15px/1.6 system-ui,'Microsoft YaHei',sans-serif;padding:24px}}h1{{margin-bottom:4px}}.intro{{max-width:1100px;color:#c0c8c7}}.legend{{position:sticky;top:0;background:#18252e;border:1px solid #40555b;padding:10px;z-index:3}}button{{padding:7px 10px;background:#293943;color:#eee;border:1px solid #58726e;margin-right:6px;cursor:pointer}}.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(340px,1fr));gap:16px;margin-top:18px}}article{{padding:14px;background:#1a252d;border:1px solid #3e4d55;border-radius:8px;overflow:hidden}}article.candidate_review{{border-color:#57a395}}article.exclude_meme,article.exclude_context{{border-color:#8d514a}}article.copyright_inspiration_only,article.text_reference{{border-color:#a48551}}article b{{word-break:break-all}}.badge{{font-size:12px;color:#b7c2bf}}img{{width:100%;height:230px;object-fit:contain;background:#0a1116}}.masked{{height:230px;display:grid;place-items:center;background:#322b2a;color:#dda493}}.vote textarea{{width:96%;height:66px;background:#0d161b;color:#eee;border:1px solid #50645f;margin-top:8px;padding:8px}}select{{width:100%;background:#19252c;color:#eee;padding:7px}}details{{color:#b9c2c0}}a{{color:#8fc6bc}}.fine{{color:#a9b4b5;font-size:13px}}
</style><body><h1>原始图片筛选与设计确认</h1><p class='intro'>视觉审阅已把明显聊天表情/贴纸、私人二维码、第三方宣传图及文字截图分类。表情包已标为排除，不会进入原型资产或材质库。只有六张图片属于需你目视决定的候选参考；它们也尚未进入游戏，必须由你确认具体可用部分。页面底部的选择尚不自动改项目，回复文件名与“保留/排除 + 用法”后我再更新。</p><p class='fine'>MHT缺失一张被聊天引用的图片。第三方游戏海报只可说明气氛方向，不可复制原图、构图、角色或标志。二维码原图已隐藏。</p><div class='legend'><button onclick="filter('all')">全部</button><button onclick="filter('candidate_review')">候选参考</button><button onclick="filter('exclude_meme')">表情包排除</button><button onclick="filter('copyright_inspiration_only')">版权参考隔离</button><button onclick="filter('text_reference')">文本参考</button><span id='counter'></span></div><main class='grid'>{''.join(cards)}</main><script>function filter(k){{let n=0;document.querySelectorAll('article').forEach(x=>{{let y=k==='all'||x.classList.contains(k);x.style.display=y?'block':'none';if(y)n++}});document.getElementById('counter').textContent='  当前 '+n+' 项'}}</script></body></html>"""
(root/"原始图片筛选确认.html").write_text(page,encoding="utf-8")
print(f"classified={len(records)} candidates={sum(r['code']=='candidate_review' for r in records)} meme_excluded={sum(r['code']=='exclude_meme' for r in records)} private_hidden={sum(r['code']=='exclude_private' for r in records)}")
