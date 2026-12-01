import pathlib
p = pathlib.Path(r"D:\shift-pixel\tools\sync_to_gitcode.ps1")
s = p.read_text(encoding="utf-8-sig")
old = '''    Invoke-Robocopy "$Source\\mht_assets"    "$Stage\\mht_assets"'''
new = '''    Invoke-Robocopy "$Source\\mht_assets"    "$Stage\\mht_assets"
    # docs/ 是 2026-11-10 起的文档唯一入口，必须随仓库同步，否则远端看不到整理后的文档。
    Invoke-Robocopy "$Source\\docs"         "$Stage\\docs"'''
assert old in s, [l for l in s.splitlines() if "mht_assets" in l]
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8-sig")
print("patched sync script: docs/ included")
