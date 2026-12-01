from pathlib import Path
r=Path(r'D:\shift-pixel')
p=r/'prototype/game_shell.gd'
lines=p.read_text(encoding='utf-8').splitlines()
report=[]
for i in range(390,406):
    line=lines[i-1]
    report.append(f'{i} indent={len(line)-len(line.lstrip())}: {line!r}')
(r/'v3_indent_report.txt').write_text('\n'.join(report),encoding='utf-8')
# Use the surrounding statement's actual indentation rather than an assumed count.
for i,line in enumerate(lines):
    if line.lstrip().startswith('option.name='):
        prev=lines[i-1]
        indent=prev[:len(prev)-len(prev.lstrip())]
        lines[i]=indent+'option.name="Policy_"+key'
p.write_text('\n'.join(lines)+'\n',encoding='utf-8')
