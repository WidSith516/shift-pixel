import pathlib

p = pathlib.Path(r"D:\shift-pixel\tools\run_regression.ps1")
s = p.read_text(encoding="utf-8-sig")

helper = '''$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $OutDir | Out-Null

# 子进程退出后句柄可能还没释放（Godot 重定向常见），读文件必须用共享读。
function Read-Shared([string]$Path) {
    if (-not (Test-Path $Path)) { return '' }
    for ($i = 0; $i -lt 40; $i++) {
        try {
            $fs = [System.IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite')
            $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
            $txt = $sr.ReadToEnd()
            $sr.Dispose(); $fs.Dispose()
            return $txt
        } catch {
            Start-Sleep -Milliseconds 150
        }
    }
    return ''
}
'''
s = s.replace('''$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $OutDir | Out-Null
''', helper, 1)

s = s.replace('''    $text = ''
    if (Test-Path $out) { $text += [System.IO.File]::ReadAllText($out) }
    if (Test-Path $err) { $text += "`n" + [System.IO.File]::ReadAllText($err) }''',
'''    $text = (Read-Shared $out) + "`n" + (Read-Shared $err)''', 1)

p.write_text(s, encoding="utf-8-sig")
print("patched", len(s))
