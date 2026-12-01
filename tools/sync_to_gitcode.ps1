<#
.SYNOPSIS
    Incremental full sync of D:\shift-pixel to https://gitcode.com/widsith/shift (main).

.DESCRIPTION
    The workspace itself is not a git repository (parallel DSH sessions write into it),
    so this script keeps a dedicated mirror clone outside the workspace, copies the
    selected source trees into it, commits and pushes.

    This repository no longer uses Git LFS at all: the remote history was replaced
    with a single clean commit (see tools/push_fresh_history.ps1) and every file is a
    plain Git object. Build outputs are simply not synced, because a 104 MB .exe would
    exceed GitCode's 100 MB per-file limit for regular Git.

    Excluded on purpose (local-only, huge or generated):
      .cli/ (Maker runtime ~300 MB), node_modules, .godot,
      research/**/datasets|models|deploy|runs/train*|checkpoints|.venv*,
      .tmp_* scratch files, session/browser profiles.

.PARAMETER Message
    Commit message used when the sync produces changes.

.PARAMETER NoPush
    Stage and commit but do not push (dry run of the content pipeline).

.EXAMPLE
    pwsh -File D:\shift-pixel\tools\sync_to_gitcode.ps1 -Message "chore: sync parallel session output"
#>
[CmdletBinding()]
param(
    [string]$Message = "chore: sync workspace snapshot",
    [switch]$NoPush
)

$ErrorActionPreference = 'Stop'
$Source = 'D:\shift-pixel'
$Stage  = Join-Path $env:TEMP 'shift_full_push'
$Remote = 'https://gitcode.com/widsith/shift.git'

function Invoke-Robocopy([string]$From, [string]$To, [string[]]$ExcludeDirs = @(), [string[]]$ExcludeFiles = @()) {
    if (-not (Test-Path $From)) { return }
    # NB: $args is a PowerShell automatic variable; using it would break splatting.
    $copyArgs = @($From, $To, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
    if ($ExcludeDirs.Count)  { $copyArgs += '/XD'; $copyArgs += $ExcludeDirs }
    if ($ExcludeFiles.Count) { $copyArgs += '/XF'; $copyArgs += $ExcludeFiles }
    # robocopy: 0-7 are success codes, 8+ are failures
    & robocopy @copyArgs | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE): $From -> $To" }
}

# ---------------------------------------------------------------- clone / refresh
if (-not (Test-Path (Join-Path $Stage '.git'))) {
    if (Test-Path $Stage) { Remove-Item -Recurse -Force $Stage }
    & git clone --quiet $Remote $Stage
    if ($LASTEXITCODE -ne 0) { throw "git clone failed" }
}

Push-Location $Stage
try {
    & git fetch --quiet origin
    & git reset --hard --quiet origin/main

    # 远端已无 LFS：确保暂存克隆里不存在任何 LFS 过滤器，否则字体等会被写成指针
    $attrsPath = Join-Path $Stage '.gitattributes'
    $attrs = @(
        "# 本仓库不使用 Git LFS：所有文件都是普通 Git 对象。",
        "# 可再生产物（Windows/Web 构建、原始截图、压缩包）不同步，见 deliverables/ARTIFACTS.md。",
        "*.exe  binary",
        "*.ttf  binary"
    ) -join "`n"
    [System.IO.File]::WriteAllText($attrsPath, $attrs + "`n",
        (New-Object System.Text.UTF8Encoding $false))

    # ------------------------------------------------------------ copy content
    Invoke-Robocopy "$Source\prototype"     "$Stage\prototype"     @('.godot', '.git')
    # 可再生产物不同步：构建目录、原始截图帧、压缩包。它们在每次提交时都会被
    # 整份重传（三份 Windows 构建 349MB + Web 81MB + 截图 72MB + 包 76MB），
    # 正是把 Git LFS 配额（2GB）用掉 1.7GB 的原因。源码与合成图仍然同步。
    Invoke-Robocopy "$Source\deliverables"  "$Stage\deliverables"  @(
        'node_modules',
        'SHIFT_Windows_v0.2', 'SHIFT_Windows_v0.3', 'SHIFT_Windows_v0.4',
        'SHIFT_全量包_v0.5',
        'SHIFT_Web_v0.4',
        'screenshots', 'screenshots_v0.3', 'screenshots_v0.4',
'models_chat', 'llama', '_whl') `
        @('*.zip', '*.rar', '*.7z', 'demo_out.log')
    Invoke-Robocopy "$Source\tools"         "$Stage\tools"         @('node_modules', '__pycache__')
    Invoke-Robocopy "$Source\mht_assets"    "$Stage\mht_assets"
    # docs/ 是 2026-11-10 起的文档唯一入口，必须随仓库同步，否则远端看不到整理后的文档。
    Invoke-Robocopy "$Source\docs"         "$Stage\docs"

    # 已绑定的 Maker 工程：只同步"我们的源码 + 项目配置"，不同步 dev-kit（urhox-libs/engine-docs 等
    # 每个工程 300 MB+，且版本由 Maker 自己管）。
    Invoke-Robocopy "$Source\maker_project\shift_bound\.project" "$Stage\maker_project\shift_bound\.project"
    Invoke-Robocopy "$Source\maker_project\shift_bound\scripts"  "$Stage\maker_project\shift_bound\scripts"
    Invoke-Robocopy "$Source\maker_project\shift_bound\assets\data" "$Stage\maker_project\shift_bound\assets\data"
    foreach ($f in @("main.lua", "project.json")) {
        $src = Join-Path $Source "maker_project\shift_bound\$f"
        if (Test-Path $src) { Copy-Item $src "$Stage\maker_project\shift_bound\" -Force }
    }

    # Maker habitat (engine + PCG graph) and a standalone root entry for Maker MCP
    Invoke-Robocopy "$Source\maker_project\shift_habitat" "$Stage\maker_project\shift_habitat"
    if (Test-Path "$Source\maker_project\SHIFT_MAKER_README.md") {
        Copy-Item "$Source\maker_project\SHIFT_MAKER_README.md" "$Stage\maker_project\" -Force
    }
    New-Item -ItemType Directory -Force "$Stage\scripts", "$Stage\assets\data" | Out-Null
    Copy-Item "$Source\maker_project\shift_habitat\scripts\habitat.lua" "$Stage\scripts\habitat.lua" -Force
    Copy-Item "$Source\maker_project\shift_habitat\assets\data\room_graph.json" "$Stage\assets\data\room_graph.json" -Force
    # scripts/main.lua with a same-directory require, so `scripts/` works as a Maker entry
    $main = [System.IO.File]::ReadAllText("$Source\maker_project\shift_habitat\main.lua")
    $main = $main.Replace('require("scripts.habitat")', 'require("habitat")')
    [System.IO.File]::WriteAllText("$Stage\scripts\main.lua", $main, (New-Object System.Text.ASCIIEncoding))

    # Research: configs / scripts / summaries only, never checkpoints or datasets
    Invoke-Robocopy "$Source\research\chinese-jev\configs" "$Stage\research\chinese-jev\configs"
    Invoke-Robocopy "$Source\research\chinese-jev\scripts" "$Stage\research\chinese-jev\scripts"
    Invoke-Robocopy "$Source\research\chinese-jev\results" "$Stage\research\chinese-jev\results"
    Invoke-Robocopy "$Source\research\psydef\configs"      "$Stage\research\psydef\configs"
    Invoke-Robocopy "$Source\research\psydef\scripts"      "$Stage\research\psydef\scripts"
    Invoke-Robocopy "$Source\research\psydef\runs"         "$Stage\research\psydef\runs" @('train', 'train_def', 'checkpoints', 'cache', 'cache_def') @('*.safetensors')

    # Root docs and helper scripts (skip scratch .tmp_*)
    Get-ChildItem $Source -File | Where-Object {
        $_.Name -notlike '.tmp_*' -and $_.Extension -in '.md', '.py', '.html'
    } | ForEach-Object { Copy-Item $_.FullName "$Stage\" -Force }

    # 剔除可再生产物：robocopy /E 只增不删，暂存克隆里会残留旧副本并被提交
    foreach ($rel in @(
        'deliverables\SHIFT_Windows_v0.2', 'deliverables\SHIFT_Windows_v0.3',
        'deliverables\SHIFT_Windows_v0.4', 'deliverables\SHIFT_Web_v0.4',
        'deliverables\screenshots', 'deliverables\screenshots_v0.3',
        'deliverables\screenshots_v0.4', 'deliverables\models_chat',
  'deliverables\llama', 'deliverables\_whl')) {
        $t = Join-Path $Stage $rel
        if (Test-Path $t) { Remove-Item $t -Recurse -Force }
    }
    Get-ChildItem (Join-Path $Stage 'deliverables') -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in '.zip', '.rar', '.7z' -or $_.Name -eq 'demo_out.log' } |
        Remove-Item -Force
    Get-ChildItem $Stage -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -in '.zip', '.rar', '.7z' } |
        Remove-Item -Force

    # ------------------------------------------------------------ purge removed docs
    # robocopy /E 只增不删：本机已经移入 docs/ 的旧 Markdown 必须从镜像里删掉，
    # 否则远端会同时存在“根目录旧文档”和“docs/ 新文档”，就是这次要修的重复问题。
    foreach ($pair in @(@("$Source", "$Stage"), @("$Source\deliverables", "$Stage\deliverables"))) {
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
    }
    if (-not $pending) {
        Write-Host 'Remote is already up to date; nothing to commit.'
        return
    }

    $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm'
    & git -c user.name=widsith -c user.email=widsith@foxmail.com commit -q -m "$Message ($stamp)"
    if ($LASTEXITCODE -ne 0) { throw 'git commit failed' }

    if ($NoPush) { Write-Host 'Committed locally (NoPush).'; return }

    # git writes progress to stderr; with $ErrorActionPreference='Stop' PowerShell 5.1
    # would turn that into a terminating NativeCommandError even on success. Relax the
    # preference for this call and rely on $LASTEXITCODE only.
    $pushOut = $null
    $pushCode = 0
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $pushOut = & git push --progress origin main 2>&1 | ForEach-Object { "$_" }
        $pushCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prevEap
    }
    $pushOut | Select-Object -Last 5 | Write-Host
    if ($pushCode -ne 0) { throw "git push failed ($pushCode)" }

    Write-Host ('Pushed ' + (& git rev-parse --short HEAD) + ' to ' + $Remote + ' main')
    & git log --oneline -3
}
finally {
    Pop-Location
}
