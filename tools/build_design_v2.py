"""
SHIFT 设计文档 v2：单屏分页 + 图形导航。
"""
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
OUT = ROOT / "deliverables" / "design2"
OUT.mkdir(parents=True, exist_ok=True)

BASE_CSS = """
:root{
  --bg:#080f14; --panel:#111c23; --panel2:#182832; --line:#2a4048;
  --text:#e4e7dc; --muted:#8fa5a3; --dim:#5f7271;
  --accent:#9ed3b4; --amber:#e0bd7c; --bad:#e39a86; --blue:#7fb2c9; --vio:#b39ac9;
}
*{box-sizing:border-box;margin:0;padding:0}
html,body{height:100%;overflow:hidden}
body{background:var(--bg);color:var(--text);
  font:15px/1.7 "Microsoft YaHei UI","Microsoft YaHei",sans-serif;
  -webkit-font-smoothing:antialiased}

/* ── 舞台：一次只显示一屏 ── */
#stage{position:fixed;inset:0;display:flex;align-items:center;justify-content:center}
.screen{position:absolute;inset:0;display:none;flex-direction:column;
  padding:52px 64px 84px;opacity:0;transition:opacity .32s ease}
.screen.on{display:flex;opacity:1}
.screen.out{display:flex;opacity:0}

/* ── 图形导航：左侧竖排图形节点，不是文字菜单 ── */
#rail{position:fixed;left:0;top:0;bottom:0;width:92px;z-index:40;
  display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;
  border-right:1px solid var(--line);background:rgba(8,15,20,.85);
  transition:width .26s ease, transform .26s ease}
#rail.collapsed{width:0;transform:translateX(-100%);overflow:hidden;border-right:none}
#rail.collapsed .node{opacity:0;pointer-events:none}
#railToggle{position:fixed;left:100px;top:18px;z-index:45;width:34px;height:34px;
  border-radius:8px;border:1px solid var(--line);background:rgba(17,28,35,.95);
  cursor:pointer;display:flex;align-items:center;justify-content:center;
  transition:left .26s ease, all .2s}
#railToggle:hover{border-color:var(--accent)}
#railToggle svg{width:16px;height:16px;fill:none;stroke:var(--muted);stroke-width:2;
  stroke-linecap:round;stroke-linejoin:round;transition:stroke .2s}
#railToggle:hover svg{stroke:var(--accent)}
#railToggle.collapsed{left:14px}
#stage{transition:margin-left .26s ease}
body.rail-off #stage{margin-left:0}
body:not(.rail-off) #stage{margin-left:0}
#foot{transition:left .26s ease}
body.rail-off #foot{left:0}
.node{width:46px;height:46px;border:1px solid var(--line);border-radius:50%;
  background:var(--panel);cursor:pointer;position:relative;
  display:flex;align-items:center;justify-content:center;
  transition:all .22s ease}
.node:hover{border-color:var(--accent);transform:scale(1.06)}
.node.on{background:var(--accent);border-color:var(--accent)}
.node.on svg{stroke:#081014}
.node svg{width:22px;height:22px;fill:none;stroke:var(--muted);stroke-width:1.6;
  stroke-linecap:round;stroke-linejoin:round;transition:stroke .2s}
.node:hover svg{stroke:var(--accent)}
.node span{position:absolute;left:56px;white-space:nowrap;font-size:12.5px;
  color:var(--muted);background:var(--panel2);padding:2px 9px;border-radius:4px;
  border:1px solid var(--line);opacity:0;pointer-events:none;transition:opacity .18s}
.node:hover span{opacity:1}

/* ── 页头 ── */
.head{display:flex;align-items:baseline;gap:16px;margin-bottom:26px;flex-shrink:0}
.head h1{font-size:26px;font-weight:600;letter-spacing:.5px}
.head .idx{font-family:Consolas,monospace;font-size:13px;color:var(--dim);letter-spacing:2px}
.head .rule{flex:1;height:1px;background:linear-gradient(90deg,var(--line),transparent)}

/* ── 内容区 ── */
.body{flex:1;min-height:0;display:flex;flex-direction:column;gap:18px}

/* 图表通用 */
.chart{background:var(--panel);border:1px solid var(--line);border-radius:10px;
  padding:20px 22px;display:flex;flex-direction:column;min-height:0}
.chart h3{font-size:13px;color:var(--dim);font-weight:500;letter-spacing:1.5px;
  text-transform:uppercase;margin-bottom:14px;flex-shrink:0}
.row{display:flex;gap:16px;flex:1;min-height:0}
.col{flex:1;display:flex;flex-direction:column;gap:16px;min-height:0}

/* 底部进度 */
#foot{position:fixed;bottom:0;left:92px;right:0;height:56px;z-index:30;
  display:flex;align-items:center;justify-content:space-between;padding:0 40px;
  background:linear-gradient(180deg,transparent,rgba(8,15,20,.95) 40%)}
#foot .dots{display:flex;gap:7px}
#foot .dot{width:26px;height:3px;background:var(--line);border-radius:2px;transition:background .25s}
#foot .dot.on{background:var(--accent)}
#foot .nav{display:flex;gap:10px}
#foot button{background:var(--panel);border:1px solid var(--line);color:var(--muted);
  padding:8px 18px;border-radius:6px;cursor:pointer;font-size:13.5px;
  font-family:inherit;transition:all .2s}
#foot button:hover{border-color:var(--accent);color:var(--accent)}
#foot button:disabled{opacity:.3;cursor:default}

/* 标签：极短 */
.lbl{font-size:12px;color:var(--dim);letter-spacing:1px}
.big{font-size:30px;font-family:Consolas,monospace;color:var(--accent);font-weight:400}
.mid{font-size:19px;font-family:Consolas,monospace;color:var(--text)}
.unit{font-size:12px;color:var(--dim);margin-left:3px}
.kv{display:flex;align-items:baseline;gap:8px}
table{border-collapse:collapse;width:100%;font-size:13.5px}
th,td{border-bottom:1px solid var(--line);padding:8px 10px;text-align:left}
th{color:var(--dim);font-weight:500;font-size:12px;letter-spacing:1px}
tr:last-child td{border-bottom:none}
.tag{display:inline-block;padding:1px 8px;border-radius:3px;font-size:11.5px;
  font-family:Consolas,monospace;white-space:nowrap}
.t-ok{background:#16301f;color:#8fd3a7;border:1px solid #27523a}
.t-half{background:#332c18;color:#e0bd7c;border:1px solid #574a24}
.t-data{background:#33221c;color:#e39a86;border:1px solid #573a30}
.t-no{background:#242424;color:#7c7c7c;border:1px solid #3a3a3a}
"""


def shell(title: str, screens: int, body: str) -> str:
    dots = "".join(f'<div class="dot" data-i="{i}"></div>' for i in range(screens))
    return f"""<!DOCTYPE html>
<html lang="zh"><head><meta charset="utf-8"><title>SHIFT · {title}</title>
<style>{BASE_CSS}</style></head><body>
<button id="railToggle" title="收起/展开边栏（Tab）"><svg viewBox="0 0 24 24"><path d="M15 6 L9 12 L15 18"/></svg></button>
<nav id="rail"></nav>
<div id="stage">
{body}
</div>
<div id="foot">
  <div class="dots">{dots}</div>
  <div class="nav">
    <button id="prev">←</button>
    <button id="next">→</button>
  </div>
</div>
<script>
const SCREEN_ICONS = window.__ICONS__;
const SCREEN_TITLES = window.__TITLES__;
const screens=[...document.querySelectorAll('.screen')];
const rail=document.getElementById('rail');
const icons=SCREEN_ICONS;
screens.forEach((s,i)=>{{
  const n=document.createElement('div');
  n.className='node';n.dataset.i=i;
  n.innerHTML=icons[i]||'<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="6"/></svg>';
  n.title=SCREEN_TITLES[i]||'';
  n.onclick=()=>show(i);
  rail.appendChild(n);
}});
let cur=0;
const railEl=document.getElementById('rail');
const railToggle=document.getElementById('railToggle');
function setRail(collapsed){{
  railEl.classList.toggle('collapsed',collapsed);
  railToggle.classList.toggle('collapsed',collapsed);
  document.body.classList.toggle('rail-off',collapsed);
  railToggle.innerHTML = collapsed
    ? '<svg viewBox="0 0 24 24"><path d="M9 6 L15 12 L9 18"/></svg>'
    : '<svg viewBox="0 0 24 24"><path d="M15 6 L9 12 L15 18"/></svg>';
  try{{localStorage.setItem('shift_rail_collapsed',collapsed?'1':'0')}}catch(e){{}}
}}
railToggle.onclick=()=>setRail(!railEl.classList.contains('collapsed'));
try{{
  if(localStorage.getItem('shift_rail_collapsed')==='1') setRail(true);
}}catch(e){{}}

function show(i){{
  if(i<0||i>=screens.length)return;
  screens.forEach((s,k)=>{{s.classList.remove('on','out');}});
  screens[i].classList.add('on');
  document.querySelectorAll('.node').forEach((n,k)=>n.classList.toggle('on',k===i));
  document.querySelectorAll('.dot').forEach((d,k)=>d.classList.toggle('on',k===i));
  cur=i;
  document.getElementById('prev').disabled=(i===0);
  document.getElementById('next').disabled=(i===screens.length-1);
}}
document.getElementById('prev').onclick=()=>show(cur-1);
document.getElementById('next').onclick=()=>show(cur+1);
document.addEventListener('keydown',e=>{{
  if(e.key==='ArrowRight'||e.key===' '){{e.preventDefault();show(cur+1);}}
  if(e.key==='ArrowLeft'){{e.preventDefault();show(cur-1);}}
  if(e.key==='Tab'){{e.preventDefault();railToggle.click();}}
}});
show(0);
</script>
</body></html>"""
