from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_design_v2.py")
src = p.read_text(encoding="utf-8")

# 1) CSS：rail 可收起
old = '''#rail{position:fixed;left:0;top:0;bottom:0;width:92px;z-index:40;
  display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;
  border-right:1px solid var(--line);background:rgba(8,15,20,.85)}'''
new = '''#rail{position:fixed;left:0;top:0;bottom:0;width:92px;z-index:40;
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
body.rail-off #foot{left:0}'''
if old in src:
    src = src.replace(old, new, 1)
    print("rail css patched")
else:
    print("A NOT FOUND")

# 2) HTML：加 toggle 按钮
old2 = '''<nav id="rail"></nav>
<div id="stage">'''
new2 = '''<button id="railToggle" title="收起/展开边栏（Tab）"><svg viewBox="0 0 24 24"><path d="M15 6 L9 12 L15 18"/></svg></button>
<nav id="rail"></nav>
<div id="stage">'''
if old2 in src:
    src = src.replace(old2, new2, 1)
    print("toggle button added")
else:
    print("B NOT FOUND")

# 3) JS：切换逻辑
old3 = '''let cur=0;'''
new3 = '''let cur=0;
const railEl=document.getElementById('rail');
const railToggle=document.getElementById('railToggle');
function setRail(collapsed){
  railEl.classList.toggle('collapsed',collapsed);
  railToggle.classList.toggle('collapsed',collapsed);
  document.body.classList.toggle('rail-off',collapsed);
  railToggle.innerHTML = collapsed
    ? '<svg viewBox="0 0 24 24"><path d="M9 6 L15 12 L9 18"/></svg>'
    : '<svg viewBox="0 0 24 24"><path d="M15 6 L9 12 L15 18"/></svg>';
  try{localStorage.setItem('shift_rail_collapsed',collapsed?'1':'0')}catch(e){}
}
railToggle.onclick=()=>setRail(!railEl.classList.contains('collapsed'));
try{
  if(localStorage.getItem('shift_rail_collapsed')==='1') setRail(true);
}catch(e){}
'''
if old3 in src:
    src = src.replace(old3, new3, 1)
    print("toggle js added")
else:
    print("C NOT FOUND")

# 4) 键盘 Tab 切换
old4 = '''  if(e.key==='ArrowLeft'){e.preventDefault();show(cur-1);}'''
new4 = '''  if(e.key==='ArrowLeft'){e.preventDefault();show(cur-1);}
  if(e.key==='Tab'){e.preventDefault();railToggle.click();}'''
if old4 in src:
    src = src.replace(old4, new4, 1)
    print("tab key added")
else:
    print("D NOT FOUND")

p.write_text(src, encoding="utf-8")
print("done")
