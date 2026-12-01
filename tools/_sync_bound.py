import pathlib

p = pathlib.Path(r"D:\shift-pixel\tools\sync_to_gitcode.ps1")
s = p.read_text(encoding="utf-8-sig")

anchor = '''    # Maker habitat (engine + PCG graph) and a standalone root entry for Maker MCP'''
add = '''    # 已绑定的 Maker 工程：只同步"我们的源码 + 项目配置"，不同步 dev-kit（urhox-libs/engine-docs 等
    # 每个工程 300 MB+，且版本由 Maker 自己管）。
    Invoke-Robocopy "$Source\\maker_project\\shift_bound\\.project" "$Stage\\maker_project\\shift_bound\\.project"
    Invoke-Robocopy "$Source\\maker_project\\shift_bound\\scripts"  "$Stage\\maker_project\\shift_bound\\scripts"
    Invoke-Robocopy "$Source\\maker_project\\shift_bound\\assets\\data" "$Stage\\maker_project\\shift_bound\\assets\\data"
    foreach ($f in @("main.lua", "project.json")) {
        $src = Join-Path $Source "maker_project\\shift_bound\\$f"
        if (Test-Path $src) { Copy-Item $src "$Stage\\maker_project\\shift_bound\\" -Force }
    }

    # Maker habitat (engine + PCG graph) and a standalone root entry for Maker MCP'''
assert anchor in s
s = s.replace(anchor, add, 1)
p.write_text(s, encoding="utf-8-sig")
print("sync script now includes bound maker project source")