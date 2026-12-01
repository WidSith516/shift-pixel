from pathlib import Path
p = Path(r"D:\shift-pixel\tools\build_design_v2.py")
src = p.read_text(encoding="utf-8")
old = '''let cur=0;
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
}catch(e){}'''
new = '''let cur=0;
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
}}catch(e){{}}'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("rewritten")
else:
    print("NOT FOUND")
