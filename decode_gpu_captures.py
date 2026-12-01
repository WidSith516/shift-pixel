from pathlib import Path
import base64, re
root=Path(r'D:\shift-pixel')
p=root/'gpu_capture_output.log'
b=p.read_bytes()
text=b.decode('utf-8-sig') if not b.startswith((b'\xff\xfe',b'\xfe\xff')) else b.decode('utf-16')
out=root/'deliverables'/'screenshots'
out.mkdir(parents=True,exist_ok=True)
for name,payload in re.findall(r'PNG_BEGIN (\w+)\s+([A-Za-z0-9+/=\s]+?)\s+PNG_END \1',text):
    path=out/f'{name}.png'
    path.write_bytes(base64.b64decode(re.sub(r'\s+','',payload)))
    print(f'{name}: {path.stat().st_size} bytes')
errors=(root/'gpu_capture_errors.log').read_bytes()
if errors.startswith((b'\xff\xfe',b'\xfe\xff')):
    err_text=errors.decode('utf-16')
else:
    err_text=errors.decode('utf-8-sig',errors='replace')
(root/'gpu_capture_errors_utf8.log').write_text(err_text,encoding='utf-8')
clean=re.sub(r'PNG_BEGIN (\w+)\s+[A-Za-z0-9+/=\s]+?\s+PNG_END \1',r'[screenshot \1 saved]',text)
(root/'gpu_capture_summary.log').write_text(clean,encoding='utf-8')
