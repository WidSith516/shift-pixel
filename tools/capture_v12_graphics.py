"""Capture strict graphical smoke from the actual v1.1 extracted package."""
from pathlib import Path
import base64,json,os,subprocess
ROOT=Path(r"D:\shift-pixel\deliverables\verify_release_dual_v1.2")
OUT=Path(r"D:\shift-pixel\deliverables\v1.2_graphical_smoke")
OUT.mkdir(parents=True,exist_ok=True)
save=OUT/"acceptance_saves";save.mkdir(exist_ok=True)
env=os.environ.copy();env["SHIFT_ACCEPTANCE_SAVE_DIR"]=str(save)
r=subprocess.run([str(ROOT/"SHIFT.exe"),"--","--smoke-v3"],cwd=ROOT,env=env,capture_output=True,text=True,encoding="utf-8",errors="replace",timeout=600)
(OUT/"stdout.log").write_text(r.stdout,encoding="utf-8");(OUT/"stderr.log").write_text(r.stderr,encoding="utf-8")
lines=r.stdout.splitlines();images=[]
for i,line in enumerate(lines):
 if line.startswith("PNG_BEGIN ") and i+2<len(lines):
  name=line.removeprefix("PNG_BEGIN ").strip()
  if lines[i+2].strip()=="PNG_END "+name:
   data=base64.b64decode(lines[i+1],validate=True);(OUT/(name+".png")).write_bytes(data);images.append(name)
accept=next((x for x in lines if x.startswith("ACCEPT_V3_JSON ")),"")
result={"exit":r.returncode,"images":images,"acceptance":accept,"executable":str(ROOT/"SHIFT.exe"),"save_directory":str(save)}
(OUT/"capture_manifest.json").write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding="utf-8")
print(json.dumps(result,ensure_ascii=False));raise SystemExit(0 if r.returncode==0 and len(images)>=3 and '"check_count":40' in accept and '"failures":[]' in accept else 1)

