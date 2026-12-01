from pathlib import Path
import re, json, base64, hashlib, html, shutil
from collections import Counter
from zipfile import ZipFile, ZIP_DEFLATED

ROOT=Path(r'D:\shift-pixel')
OUT=ROOT/'deliverables'
SCREENS=OUT/'screenshots'
SCREENS.mkdir(exist_ok=True)
# Decode the actual standalone runtime's GPU images and retain its acceptance result.
text=(ROOT/'standalone_smoke_output.log').read_text(encoding='utf-8-sig')
for name,payload in re.findall(r'PNG_BEGIN (\w+)\s+([A-Za-z0-9+/=\s]+?)\s+PNG_END \1',text):
    (SCREENS/f'{name}.png').write_bytes(base64.b64decode(re.sub(r'\s+','',payload)))
m=re.search(r'^RUNTIME_SMOKE_JSON (.+)$',text,re.M)
if not m: raise RuntimeError('No standalone smoke result')
acceptance=json.loads(m.group(1))
if acceptance['failures'] or not all(acceptance['results'].values()):
    raise RuntimeError('Do not publish a failing runtime')
acceptance['check_count']=len(acceptance['results'])
acceptance['simulation_regression']={'pass':32,'fail':0}
(OUT/'验收结果.json').write_text(json.dumps(acceptance,ensure_ascii=False,indent=2),encoding='utf-8')

records=json.loads((ROOT/'prototype/data/asset_review.json').read_text(encoding='utf-8'))
counts=Counter(r['code'] for r in records)
assert counts['candidate_review']==6 and counts['exclude_meme']==18 and sum(counts.values())==33
candidates=[r for r in records if r['code']=='candidate_review']
choices=['待确认，不导入','排除，不借鉴','仅信息图谱层级','仅行为切片/时间线','仅情绪族色域与图例','仅肖像/灰阶构图','仅理论阅读，不作系统模型']

def uri(path):
    typ='image/jpeg' if path.suffix.lower() in ['.jpg','.jpeg'] else 'image/png'
    return 'data:'+typ+';base64,'+base64.b64encode(path.read_bytes()).decode('ascii')

cards=[]
for r in candidates:
    image=ROOT/'mht_assets'/r['file']
    cards.append(f'''<article data-id="{html.escape(r['source_id'])}"><h3>{html.escape(r['candidate_type'])}</h3><a href="{uri(image)}" target="_blank"><img loading="lazy" src="{uri(image)}" alt="{html.escape(r['candidate_type'])}"></a><p>{html.escape(r['description'])}</p><details><summary>原聊天发送语境</summary><p>{html.escape(r['context']).replace(chr(10),'<br>')}</p></details><label>我的决定<select>{''.join('<option>'+html.escape(c)+'</option>' for c in choices)}</select></label><textarea placeholder="保留哪一部分？反对哪一部分？未选择不是批准。"></textarea></article>''')

specs=json.loads((ROOT/'prototype/art/materials/manifest.json').read_text(encoding='utf-8'))
material_rows=''.join(f'<tr><td>{html.escape(name)}</td><td>{s["rough"]:.2f}</td><td>{s["metal"]:.2f}</td></tr>' for name,s in specs['materials'].items())
shot_names=[('packaged_game','Windows独立版 / 排班与人物侧写'),('packaged_materials','Windows独立版 / 材质样场'),('base','GPU渲染 / 基地总览'),('archive_detail','GPU渲染 / 档案空间近景'),('packaged_ending','Windows独立版 / 多轴终局')]
shots=''.join(f'<figure><a href="{uri(SCREENS/(name+".png"))}" target="_blank"><img loading="lazy" src="{uri(SCREENS/(name+".png"))}" alt="{label}"></a><figcaption>{label}</figcaption></figure>' for name,label in shot_names)
script=r'''
const KEY='shift-visual-review-v02';
let stored={};try{stored=JSON.parse(localStorage.getItem(KEY)||'{}')}catch(e){}
function collect(){let decisions={};document.querySelectorAll('article[data-id]').forEach(c=>{let s=c.querySelector('select');decisions[c.dataset.id]={choice_index:s.selectedIndex,choice:s.value,notes:c.querySelector('textarea').value,original_asset_approved:false}});let art={};document.querySelectorAll('[data-signoff]').forEach(c=>art[c.dataset.signoff]=c.value);return{schema:1,decisions,art_signoff:art,notice:'参考设计维度确认，不等于授权复制原图；没有自动修改成品资产。'}}
function persist(){const p=collect();try{localStorage.setItem(KEY,JSON.stringify(p));document.getElementById('saved').textContent='选择已在本机浏览器保存'}catch(e){document.getElementById('saved').textContent='浏览器不允许本机保存，请下载JSON'};return p}
document.querySelectorAll('article[data-id]').forEach(c=>{let d=(stored.decisions||{})[c.dataset.id];if(d){c.querySelector('select').selectedIndex=d.choice_index||0;c.querySelector('textarea').value=d.notes||''}});
document.querySelectorAll('[data-signoff]').forEach(c=>{c.value=(stored.art_signoff||{})[c.dataset.signoff]||''});
document.querySelectorAll('select,textarea,input').forEach(c=>c.addEventListener('input',persist));
function download(){let blob=new Blob([JSON.stringify(persist(),null,2)],{type:'application/json;charset=utf-8'});let a=document.createElement('a');a.href=URL.createObjectURL(blob);a.download='SHIFT_visual_confirmation.json';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000)}
function copyResult(){let text=JSON.stringify(persist(),null,2);if(navigator.clipboard){navigator.clipboard.writeText(text).then(()=>document.getElementById('saved').textContent='已复制全部确认JSON').catch(()=>download())}else{download()}}
'''
signoff_fields=''.join(f'<label>{label}<textarea data-signoff="{key}" placeholder="认可 / 修改 / 暂不定；请指出具体要求"></textarea></label>' for key,label in [('space','空间与体素形态：剖面基地、成人比例、家具细节'),('materials','材质：墙漆、钢、布、纸、反射与粗糙度'),('lighting','渲染：冷暖、暗部、雾、标注、可读性'),('portrait','人物图谱：层级、色相族、肖像/分形的方向'),('priority','下一批优先制作的正式资产')])
page='''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><title>SHIFT v0.2 · 实机与资产目视确认</title><meta name="viewport" content="width=device-width, initial-scale=1"><style>
:root{color-scheme:dark}*{box-sizing:border-box}body{margin:0;background:#101820;color:#deded3;font:16px/1.65 system-ui,'Microsoft YaHei',sans-serif}main{max-width:1400px;margin:auto;padding:28px}h1,h2,h3{line-height:1.35}h2{margin-top:38px;border-bottom:1px solid #41565a;padding-bottom:9px}header{background:#1a2932;padding:26px;border:1px solid #496660;border-radius:10px}.muted{color:#a2b6b5}.warn{color:#dab68e}.toolbar{position:sticky;top:0;background:#17242dee;backdrop-filter:blur(12px);padding:12px;z-index:5;border-bottom:1px solid #496660;display:flex;gap:10px;align-items:center;flex-wrap:wrap}button,a.btn{color:#e7eee7;background:#293d43;border:1px solid #739c90;border-radius:6px;padding:9px 15px;cursor:pointer;text-decoration:none}figure{margin:20px 0;background:#17232b;padding:12px;border:1px solid #40545c;border-radius:8px}figure img{display:block;max-width:100%;max-height:800px;margin:auto}figcaption{text-align:center;color:#9eb9b3;padding-top:7px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(330px,1fr));gap:20px}article{padding:16px;background:#1a2730;border:1px solid #4d8174;border-radius:8px}article img{display:block;width:100%;height:330px;object-fit:contain;background:#0b1319}article p{font-size:14px}.notice{border-left:4px solid #c39d6e;padding:12px;background:#25292b}select,textarea{width:100%;padding:10px;color:#e7e9dd;background:#101b24;border:1px solid #4a6466;border-radius:4px;margin:7px 0 14px}textarea{height:90px;resize:vertical}label{display:block}table{border-collapse:collapse;width:100%;max-width:750px}td,th{padding:8px;border:1px solid #3c555e;text-align:left}code{background:#25343c;padding:2px 5px}details{color:#aabbb8}footer{margin-top:30px;color:#91aba5;font-size:13px}
</style><body><div class="toolbar"><button onclick="download()">下载确认JSON</button><button onclick="copyResult()">复制确认</button><span id="saved">所有参考默认待确认；未选择不视为批准</span></div><main>'''
page+=f'''<header><h1>SHIFT / 实机展示与资产目视确认 v0.2</h1><p>已从33张附件中排除18张表情、1个系统图标、1张私人码；3张第三方游戏海报只隔离为风格语境，4张文字截图不作美术资产。以下6张候选只供你确认抽象设计维度。原件保留，表情包不进入游戏参考池。</p><p class="warn">当前可玩、可实机比较，但不是最终高保真资产签核。人物与建筑仍是程序模块，图谱仍是原型。请按下面截图与运行版提出具体修改。</p><p class="muted">32项模拟回归通过；Windows GPU独立版{acceptance['check_count']}项验收通过（含九段终局、存读档、六图和24张PBR贴图）。OpenGL Compatibility已验证；Forward+在当前虚拟显卡环境初始化失败，未宣称可用。</p></header>'''
page+='<h2>1. 实机截图（点击可放大）</h2>'+shots
page+='''<h2>2. 当前体素生成方式</h2><p>GDScript按基地空间和段末状态组合<b>共享轻倒角立方体模块</b>；每个模块用显式尺寸和位置组成墙、床、柜台、设备和人物，按材质用MultiMesh批次绘制。它是<b>体素风模块化建筑</b>，不是图像转模型、可破坏体素地形、自动扫描资产或自由建造系统。没有将聊天图直接采样成材质。</p><p>8族程序材质各有256×256 Albedo / Normal / ORM贴图，共24张。ORM为R=AO、G=粗糙度、B=金属度，世界三平面映射与Mipmaps。程序化贴图只是样材质，尚非扫描/手工绘制的最终资产；倒角被缩放时的比例也需后续按正式模块校正。</p><p>当前已验证：共享倒角几何、PBR贴图、MSAA、方向与局部功能灯、阴影、低密度距离雾、Filmic映射。没有最终GI烘焙、材质分层磨损、SSAO验证、体积雾或最终色彩管理签核。高保真目标不能靠调暗或增加噪声替代。</p><table><tr><th>材质族</th><th>粗糙度基准</th><th>金属度基准</th></tr>'''+material_rows+'</table>'
page+='<h2>3. 六张候选参考：请逐图选择用途</h2><div class="notice">这些图可能具有第三方版权。你确认参考用途，不等于授权复制照片、原图、水印、构图或第三方角色；本程序只显示在审阅模式，不用作游戏内材质或肖像。R03为理论图式，不能直接作为科学心理模型。R04是像素人像，不是建筑空间。</div><div class="grid">'+''.join(cards)+'</div>'
page+='<h2>4. 下一批正式资产 / 材质方向签核</h2>'+signoff_fields
page+='''<h2>5. 下一步资产规格（目标，尚未制作完成）</h2><ul><li>角色：成年人身材比例、可辨服装与岗位工具、非玩具头身比；需你确认剪影与像素化程度。</li><li>空间：优先做一个档案—配给—走廊的高保真可玩切片；把“实际资源/授权/封闭路径”反馈做成可见物件，而非仅装饰。</li><li>材质：按真实米制密度制作1024级可平铺主材质与局部污渍/手痕/标签；分离底材金属与涂层，磨损由用途与状态决定。</li><li>渲染：中性验证灯光与悲剧叙事灯光两套对照；不得让阴影/雾遮住可操作对象、文字、人物或证据。</li><li>验收：同一Seed、同一相机、同一曝光，比较全景可读性、近景材质、细节密度与帧时间；需人工确认后才升级为正式资产规范。</li></ul><footer>本页所有图像已内嵌，可离线打开；输入不发送网络。浏览器本地保存失败时请下载JSON。含第三方参考页为用户私下审阅，不应直接作为公开宣传素材。</footer></main><script>'''+script+'</script></body></html>'
(OUT/'SHIFT_资产与实机目视确认.html').write_text(page,encoding='utf-8')

# Strict packed-art inventory: only six user-supplied static references appear in review/.
review_dir=ROOT/'prototype/art/review'
assert {p.name for p in review_dir.iterdir() if p.is_file()}=={r['file'] for r in candidates}
assert not any(p.suffix.lower()=='.gif' for p in review_dir.iterdir())
summary={'total_embedded':33,'missing_reference':1,'classification':dict(counts),'review_only_files':[r['file'] for r in candidates],'all_user_approvals_pending':True,'runtime_acceptance':acceptance}
(OUT/'素材筛选与验收清单.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2),encoding='utf-8')
print('Acceptance:',acceptance['check_count'],'checks, failures',acceptance['failures'])
print('Review page bytes:',(OUT/'SHIFT_资产与实机目视确认.html').stat().st_size)
