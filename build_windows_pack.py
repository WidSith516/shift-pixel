from pathlib import Path
import struct, hashlib, shutil, json
ROOT=Path(r'D:\shift-pixel')
PROJECT=ROOT/'prototype'
OUT=ROOT/'deliverables'/'SHIFT_Windows_v0.3'
OUT.mkdir(parents=True,exist_ok=True)
TEMPLATE=Path(r'C:\Users\admin\AppData\Roaming\Godot\export_templates\4.7.2.stable\windows_release_x86_64.exe')
# Standard unencrypted Godot PCK v2. Absolute offsets, file_base=0.
# Scripts remain GDScript source, images raw PNG/JPG decoded by the game.
entries=[]
for p in sorted(PROJECT.rglob('*')):
    if not p.is_file() or '.godot' in p.parts: continue
    if p.suffix not in {'.gd','.tscn','.json','.png','.jpg','.txt'}: continue
    if p.relative_to(PROJECT).parts[0]=='tests': continue
    if p.name in {'render_review.gd'}: continue
    entries.append((p.relative_to(PROJECT).as_posix(),p.read_bytes()))
entries.append(('project.binary',(ROOT/'deliverables'/'project.binary').read_bytes()))
# No class_name scripts are used. Provide the standard empty class cache.
entries.append(('.godot/global_script_class_cache.cfg',b'list=[]\n'))
header=struct.pack('<6IQ',0x43504447,2,4,7,2,0,0)+bytes(64)+struct.pack('<I',len(entries))
index_size=0
for name,content in entries:
    n=len(('res://'+name).encode('utf-8'))
    n=(n+3)//4*4
    index_size+=4+n+8+8+16+4
start=(len(header)+index_size+15)//16*16
offset=start
index=bytearray()
body=bytearray()
for name,content in entries:
    path=('res://'+name).encode('utf-8')
    n=(len(path)+3)//4*4
    index.extend(struct.pack('<I',n)+path+bytes(n-len(path)))
    index.extend(struct.pack('<QQ',offset,len(content))+hashlib.md5(content).digest()+struct.pack('<I',0))
    body.extend(content)
    pad=(-len(content))%16
    body.extend(bytes(pad)); offset+=len(content)+pad
pack=header+index+bytes(start-len(header)-len(index))+body
pck=OUT/'SHIFT.pck';pck.write_bytes(pack)
exe=OUT/'SHIFT.exe';shutil.copyfile(TEMPLATE,exe)
manifest={'pack_format':'Godot PCK v2 unencrypted','runtime':'official 4.7.2 Windows release x86_64 template, unmodified','files':len(entries),'content_bytes':len(pack),'exe_sha256':hashlib.sha256(exe.read_bytes()).hexdigest(),'pck_sha256':hashlib.sha256(pack).hexdigest()}
(OUT/'build_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
print(json.dumps(manifest,indent=2));print(str(OUT))
