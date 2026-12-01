from pathlib import Path
r=Path(r'D:\shift-pixel\prototype')
p=r/'game_shell.gd'
s=p.read_text(encoding='utf-8')
for i,line in enumerate(s.splitlines(),1):
    if 'option.name=' in line or 'Policy_' in line:
        print(i,repr(line),[ord(c) for c in line[:8]])
s='\n'.join(('   '+line.lstrip() if line.lstrip().startswith('option.name=') else line) for line in s.splitlines())+'\n'
p.write_text(s,encoding='utf-8')
p=r/'ecology_runtime.gd'
s=p.read_text(encoding='utf-8')
lines=s.splitlines()
# Remove the first of two duplicate unfinished blocks, retaining the tested event.
out=[]
i=0
while i<len(lines):
    if i+5<len(lines) and lines[i].strip()=='if not a.done:' and '截止时间未完成' in lines[i+2] and lines[i+3].strip()=='if not a.done:':
        i+=3
        continue
    out.append(lines[i]);i+=1
s='\n'.join(out)+'\n'
s=s.replace('if a.wait>1.2:_yield(a)','if a.wait>1.2 and (str(a.id)>blocker or str(actors[blocker].status) not in ["walking","idle_walk"]):_yield(a)')
p.write_text(s,encoding='utf-8')
print('Normalized policy indent; removed duplicate unfinished block; updated yield priority.')
