from pathlib import Path
p=Path(r'D:\shift-pixel\prototype\graybox_3d_view.gd')
s=p.read_text(encoding='utf-8')
first=s.index('func _draw_routes() -> void:')
second=s.index('func _draw_routes() -> void:',first+1)
end=s.index('\nfunc _box(',second)
s=s[:second]+s[end:]
p.write_text(s,encoding='utf-8')
print('Removed duplicate legacy route renderer.')
