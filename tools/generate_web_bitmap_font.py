from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "prototype"
FONT_PATH = PROJECT / "fonts" / "NotoSansSC-Regular.ttf"
FONT_LICENSE = PROJECT / "fonts" / "NotoSansSC-OFL.txt"
OUT_FNT = PROJECT / "fonts" / "SubmissionCJK.fnt"
OUT_PNG = PROJECT / "fonts" / "SubmissionCJK.png"
CELL = 32
COLS = 32
WIDTH = COLS * CELL
FONT_SIZE = 23
EXCLUDED = {".godot", "tests"}


def collect() -> str:
    chars = set(chr(i) for i in range(0x20, 0x7F))
    ranges = [(0x3000,0x303F),(0xFF00,0xFFEF),(0x3400,0x4DBF),(0x4E00,0x9FFF),(0xF900,0xFAFF)]
    def keep(c: str) -> bool:
        o=ord(c)
        return any(a<=o<=b for a,b in ranges)
    for path in PROJECT.rglob("*"):
        if not path.is_file() or any(part in EXCLUDED for part in path.relative_to(PROJECT).parts):
            continue
        if path.suffix.lower() not in {".gd",".csv",".json",".tscn",".tres",".txt",".cfg"}:
            continue
        try: text=path.read_text(encoding="utf-8")
        except UnicodeDecodeError: continue
        chars.update(c for c in text if keep(c))
    chars.update("耗竭线班次结束后果继续设施场景居民供给岗位观察安排交班缺员短缺规则模型版本中文英文报告来源未知开始新班次选择情境简体退出返回主菜单内容与说明");
    return "".join(sorted(chars,key=ord))


def main() -> None:
    if not FONT_PATH.is_file() or not FONT_LICENSE.is_file(): raise SystemExit("Noto Sans SC source/license missing")
    if OUT_FNT.exists() or OUT_PNG.exists(): raise SystemExit("Output font already exists; refusing overwrite")
    chars=collect(); rows=math.ceil(len(chars)/COLS); height=rows*CELL
    face=ImageFont.truetype(str(FONT_PATH),FONT_SIZE)
    atlas=Image.new("RGBA",(WIDTH,height),(0,0,0,0)); draw=ImageDraw.Draw(atlas)
    records=[]
    for i,ch in enumerate(chars):
        x=(i%COLS)*CELL; y=(i//COLS)*CELL
        bbox=draw.textbbox((0,0),ch,font=face,stroke_width=0)
        gx=x+2; gy=y+1
        draw.text((gx,gy),ch,font=face,fill=(255,255,255,255),stroke_width=0)
        left,top,right,bottom=bbox
        advance=max(1,round(face.getlength(ch)))
        records.append((ord(ch),gx,gy,CELL,CELL,0,0,advance))
    atlas.save(OUT_PNG,format="PNG",optimize=True,compress_level=9)
    lines=[
      'info face="Noto Sans SC Bitmap" size="23" bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=0,0',
      f'common lineHeight={CELL} base={FONT_SIZE} scaleW={WIDTH} scaleH={height} pages=1 packed=0',
      'page id=0 file="SubmissionCJK.png"',
      f'chars count={len(records)}',
    ]
    for code,x,y,w,h,xo,yo,advance in records:
        lines.append(f'char id={code} x={x} y={y} width={w} height={h} xoffset={xo} yoffset={yo} xadvance={advance} page=0 chnl=15')
    lines.append('kernings count=0')
    OUT_FNT.write_text("\n".join(lines)+"\n",encoding="utf-8",newline="\n")
    print(json.dumps({"font":str(OUT_FNT),"atlas":str(OUT_PNG),"characters":len(chars),"atlas_size":[WIDTH,height],"atlas_bytes":OUT_PNG.stat().st_size},ensure_ascii=False))

if __name__=="__main__": main()
