from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\game_shell.gd")
src = p.read_text(encoding="utf-8")

old = ''' text.text="[font_size=29]"+str(e.title)+"[/font_size]\\n\\n[b]职称与身份[/b]\\n"+str(e.career)+"\\n\\n[b]互助与社区[/b]\\n"+str(e.community)+"\\n\\n[b]记录与责任[/b]\\n"+str(e.testimony)+"\\n\\n独立轴：\\n"
 for key in e.axes:text.text+=str(key)+"  "+str(e.axes[key])+"\\n"
 text.text+="\\n"+str(e.fixed)'''

new = ''' # 每段结论都标出是谁的版本、覆盖到哪里。不合并成一个「客观总结」。
 var sp:Dictionary=e.get("spokespeople",{})
 text.text="[font_size=29]"+str(e.title)+"[/font_size]\\n"
 for block in [["career","职称与身份"],["community","互助与社区"],["testimony","记录与责任"]]:
  var key=block[0]
  var meta:Dictionary=sp.get(key,{})
  text.text+="\\n[b]"+str(block[1])+"[/b]"
  if not meta.is_empty():
   text.text+="  [color=#7f9390]（"+str(meta.get("label",""))+"）[/color]"
  text.text+="\\n"+str(e[key])
  if not meta.is_empty():
   text.text+="\\n[color=#7f9390]这句话覆盖不到："+str(meta.get("covers",""))+"[/color]"
 text.text+="\\n\\n[color=#a4c6a8]独立轴[/color]\\n"
 for key in e.axes:text.text+=str(key)+"  "+str(e.axes[key])+"\\n"
 text.text+="\\n[color=#d9b983]"+str(e.fixed)+"[/color]"'''

if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("ending UI patched")
else:
    print("ANCHOR NOT FOUND")
