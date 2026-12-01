<#
.SYNOPSIS
    用**不含任何 LFS 对象**的全新历史替换远端 main。

.DESCRIPTION
    远端 LFS 被清空后，旧提交里的 LFS 指针会全部变成坏引用（文件拉不下来）。
    这个脚本不去修旧历史，而是直接构造一个单提交的干净历史：
      · 不含 .gitattributes 的 LFS 过滤器（字体等改为普通 Git 文件）
      · 不含 Windows/Web 构建、原始截图、压缩包（可再生产物）
      · 工作区本身不动，只读它
    默认 **只准备不推送**，必须显式加 -Confirm 才会 force-push。

.PARAMETER Confirm
    真正执行 git push --force。不加时只构建并显示将要推送的内容。

.EXAMPLE
    pwsh -File D:\shift-pixel\tools\push_fresh_history.ps1
    pwsh -File D:\shift-pixel\tools\push_fresh_history.ps1 -Confirm
#>
[CmdletBinding()]
param([switch]$Confirm)

$ErrorActionPreference = 'Stop'
$Source = 'D:\shift-pixel'
$Work   = Join-Path $env:TEMP 'shift_clean_push'
$Remote = 'https://gitcode.com/widsith/shift.git'

function Invoke-Robocopy([string]$From, [string]$To, [string[]]$ExcludeDirs = @(),
		[string[]]$ExcludeFiles = @()) {
	if (-not (Test-Path $From)) { return }
	$copyArgs = @($From, $To, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP')
	if ($ExcludeDirs.Count)  { $copyArgs += '/XD'; $copyArgs += $ExcludeDirs }
	if ($ExcludeFiles.Count) { $copyArgs += '/XF'; $copyArgs += $ExcludeFiles }
	& robocopy @copyArgs | Out-Null
	if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE): $From -> $To" }
}

Write-Host "== 1/5 重建干净工作目录 ==" -ForegroundColor Cyan
if (Test-Path $Work) { Remove-Item $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null

Invoke-Robocopy "$Source\prototype"    "$Work\prototype"    @('.godot', '.git')
Invoke-Robocopy "$Source\deliverables" "$Work\deliverables" @(
	'node_modules',
	'SHIFT_Windows_v0.2', 'SHIFT_Windows_v0.3', 'SHIFT_Windows_v0.4',
	'SHIFT_Web_v0.4',
	'screenshots', 'screenshots_v0.3', 'screenshots_v0.4') `
	@('*.zip', '*.rar', '*.7z', 'demo_out.log')
Invoke-Robocopy "$Source\tools"      "$Work\tools"      @('node_modules', '__pycache__')
Invoke-Robocopy "$Source\mht_assets" "$Work\mht_assets"
Invoke-Robocopy "$Source\docs"       "$Work\docs"
Invoke-Robocopy "$Source\maker_project\shift_bound\.project"      "$Work\maker_project\shift_bound\.project"
Invoke-Robocopy "$Source\maker_project\shift_bound\scripts"       "$Work\maker_project\shift_bound\scripts"
Invoke-Robocopy "$Source\maker_project\shift_bound\assets\data"   "$Work\maker_project\shift_bound\assets\data"
Invoke-Robocopy "$Source\maker_project\shift_habitat"             "$Work\maker_project\shift_habitat"
Invoke-Robocopy "$Source\research\chinese-jev\configs" "$Work\research\chinese-jev\configs"
Invoke-Robocopy "$Source\research\chinese-jev\scripts" "$Work\research\chinese-jev\scripts"
Invoke-Robocopy "$Source\research\chinese-jev\results" "$Work\research\chinese-jev\results"
Invoke-Robocopy "$Source\research\psydef\configs"      "$Work\research\psydef\configs"
Invoke-Robocopy "$Source\research\psydef\scripts"      "$Work\research\psydef\scripts"
Invoke-Robocopy "$Source\research\psydef\runs"         "$Work\research\psydef\runs" `
	@('train', 'train_def', 'checkpoints', 'cache', 'cache_def') @('*.safetensors')

Get-ChildItem $Source -File | Where-Object {
	$_.Name -notlike '.tmp_*' -and $_.Extension -in '.md', '.py', '.html'
} | ForEach-Object { Copy-Item $_.FullName "$Work\" -Force }

Write-Host "== 2/5 写入不含 LFS 的 .gitattributes ==" -ForegroundColor Cyan
# 字体 6.6/6.6/10.1 MB，远低于 100 MB 常规 Git 上限，直接走普通 Git
$attrs = @(
	"# 本仓库不再使用 Git LFS：所有文件都是普通 Git 对象。",
	"# 可再生产物（Windows/Web 构建、原始截图、压缩包）不同步，需要时用 tools/ 下脚本重建。",
	"*.exe  binary",
	"*.ttf  binary"
) -join "`n"
[System.IO.File]::WriteAllText((Join-Path $Work '.gitattributes'),
	$attrs + "`n", (New-Object System.Text.UTF8Encoding $false))

Write-Host "== 3/5 初始化仓库并做单提交 ==" -ForegroundColor Cyan
Push-Location $Work
try {
	& git init --quiet -b main
	& git config user.name  'shift-sync'
	& git config user.email 'shift-sync@local'
	& git config core.autocrlf false
	& git add -A
	$msg = "chore: clean history without Git LFS`n`nEverything that used to live in LFS is now plain Git (fonts are 6-23MB).`nRegenerable artifacts stay local."
	& git commit --quiet -m $msg
	if ($LASTEXITCODE -ne 0) { throw "commit failed" }

	$count = (& git ls-files | Measure-Object -Line).Lines
	$size = 0
	& git ls-tree -r -l HEAD | ForEach-Object {
		$f = ($_ -split '\s+')
		if ($f.Count -ge 4 -and $f[3] -match '^\d+$') { $size += [int64]$f[3] }
	}
	Write-Host ("   文件 {0} 个，树体积 {1:N1} MB" -f $count, ($size / 1MB))

	Write-Host "== 4/5 检查是否还有 LFS 指针 ==" -ForegroundColor Cyan
	$lfsCount = (& git lfs ls-files 2>&1 | Measure-Object -Line).Lines
	Write-Host "   LFS 跟踪文件数: $lfsCount"
	if ($lfsCount -gt 0) { throw "仍有文件被 LFS 跟踪，请检查 .gitattributes" }

	if (-not $Confirm) {
		Write-Host ""
		Write-Host "== 5/5 未推送（默认只准备）==" -ForegroundColor Yellow
		Write-Host "确认远端 LFS 已清空、且接受用这个单提交历史替换 main 后，执行："
		Write-Host "    pwsh -File D:\shift-pixel\tools\push_fresh_history.ps1 -Confirm" -ForegroundColor Yellow
		return
	}

	Write-Host "== 5/5 force-push 到 main ==" -ForegroundColor Cyan
	$existing = (& git remote 2>$null) -join ","
	if ($existing -match "origin") { & git remote remove origin }
	& git remote add origin 'https://gitcode.com/widsith/shift.git'
	& git push --force origin main
	if ($LASTEXITCODE -ne 0) { throw "push failed ($LASTEXITCODE)" }
	Write-Host "完成：远端 main 已替换为无 LFS 的干净历史。" -ForegroundColor Green
}
finally {
	Pop-Location
}
