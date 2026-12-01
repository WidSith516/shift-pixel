from pathlib import Path
import base64, json, re, hashlib
ROOT=Path(r'D:\shift-pixel')
text=(ROOT/'v3_gpu_output.log').read_text(encoding='utf-8-sig')
OUT=ROOT/'deliverables'/'screenshots_v0.3'
OUT.mkdir(parents=True,exist_ok=True)
for m in re.finditer(r'PNG_BEGIN (\w+)\s+([A-Za-z0-9+/=\s]+?)\s+PNG_END \1',text):
    payload=base64.b64decode(re.sub(r'\s+','',m.group(2)))
    p=OUT/(m.group(1)+'.png')
    p.write_bytes(payload)
    print(p.name,len(payload),hashlib.sha256(payload).hexdigest())
match=re.search(r'^ACCEPT_V3_JSON (.+)$',text,re.M)
if not match:raise RuntimeError('No acceptance summary')
result=json.loads(match.group(1))
result['tested_pck_sha256']=hashlib.sha256((ROOT/'deliverables/SHIFT_Windows_v0.3/SHIFT.pck').read_bytes()).hexdigest()
(ROOT/'deliverables'/'验收结果_v0.3.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf-8')
print('ACCEPTANCE',result['check_count'],'failures',result['failures'])
