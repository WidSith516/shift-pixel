import pathlib

p = pathlib.Path(r"D:\shift-pixel\tools\sync_to_gitcode.ps1")
s = p.read_text(encoding="utf-8-sig")

old = """    # ------------------------------------------------------------ commit / push
    & git add -A
    $pending = & git status --porcelain"""
new = """    # ------------------------------------------------------------ commit / push
    # git 会把 LF/CRLF 警告写到 stderr；$ErrorActionPreference='Stop' 在 PS 5.1 下
    # 会把它当成终止错误，导致 add 直接失败。这里只靠退出码判断，不靠异常。
    $prevEapAdd = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & git add -A 2>&1 | Out-Null
        $pending = & git status --porcelain 2>&1
    }
    finally {
        $ErrorActionPreference = $prevEapAdd
    }"""
assert old in s, "add block not found"
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8-sig")
print("sync script hardened")