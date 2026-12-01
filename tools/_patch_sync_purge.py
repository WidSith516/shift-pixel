import pathlib

p = pathlib.Path(r"D:\shift-pixel\tools\sync_to_gitcode.ps1")
s = p.read_text(encoding="utf-8-sig")

anchor = '''    # ------------------------------------------------------------ commit / push
    & git add -A'''
purge = '''    # ------------------------------------------------------------ purge removed docs
    # robocopy /E 只增不删：本机已经移入 docs/ 的旧 Markdown 必须从镜像里删掉，
    # 否则远端会同时存在“根目录旧文档”和“docs/ 新文档”，就是这次要修的重复问题。
    foreach ($pair in @(@("$Source", "$Stage"), @("$Source\\deliverables", "$Stage\\deliverables"))) {
        $srcDir = $pair[0]; $dstDir = $pair[1]
        if (-not (Test-Path $dstDir)) { continue }
        Get-ChildItem $dstDir -File -Filter *.md | ForEach-Object {
            $rel = $_.Name
            if (-not (Test-Path (Join-Path $srcDir $rel))) {
                Remove-Item $_.FullName -Force
                Write-Host ("purged stale doc: " + $_.FullName)
            }
        }
    }

    # ------------------------------------------------------------ commit / push
    & git add -A'''
assert anchor in s
s = s.replace(anchor, purge, 1)
p.write_text(s, encoding="utf-8-sig")
print("patched purge block")
