<#
.SYNOPSIS
    一条命令跑完 SHIFT 的构建流水线：烘焙 → 回归 → Windows → Web → 截图 → 摘要。

.DESCRIPTION
    任一步失败即中止，并在结尾打印每一步的耗时与结果。
    产物全部落在 deliverables/ 下；仓库不同步这些产物（见 deliverables/ARTIFACTS.md）。

.EXAMPLE
    pwsh -File .\tools\build_all.ps1
    pwsh -File .\tools\build_all.ps1 -SkipRegression
#>
[CmdletBinding()]
param(
	[switch]$SkipRegression,
	[switch]$SkipCaptures,
	[string]$Groups = 'entry,demo,poses,head,expr,parts'
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

$results = [System.Collections.Generic.List[object]]::new()

function Run-Step([string]$Name, [scriptblock]$Body) {
	Write-Host ""
	Write-Host "==== $Name ====" -ForegroundColor Cyan
	$sw = [System.Diagnostics.Stopwatch]::StartNew()
	# 原生程序往 stderr 写警告很常见（Pillow、git、Godot 都会），
	# 在 'Stop' 下会被当成致命错误而中断，所以这里放宽到 'Continue'，
	# 用 $LASTEXITCODE 判定成败。
	$prevEap = $ErrorActionPreference
	$ErrorActionPreference = 'Continue'
	try {
		& $Body
		$ErrorActionPreference = $prevEap
		if ($LASTEXITCODE -ne 0 -and $null -ne $LASTEXITCODE) {
			throw "exit code $LASTEXITCODE"
		}
		$sw.Stop()
		$results.Add([pscustomobject]@{ Step = $Name; Ok = $true; Sec = [math]::Round($sw.Elapsed.TotalSeconds, 1) })
		Write-Host "---- $Name OK ($([math]::Round($sw.Elapsed.TotalSeconds,1))s)" -ForegroundColor Green
	}
	catch {
		$sw.Stop()
		$results.Add([pscustomobject]@{ Step = $Name; Ok = $false; Sec = [math]::Round($sw.Elapsed.TotalSeconds, 1) })
		Write-Host "---- $Name FAILED: $_" -ForegroundColor Red
		throw
	}
}

Write-Host "SHIFT build pipeline @ $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Yellow

Run-Step 'bake avatar assets' {
	python .\tools\bake_avatar.py
}

if (-not $SkipRegression) {
	Run-Step 'full regression' {
		& (Join-Path $PSScriptRoot 'run_regression.ps1')
	}
} else {
	Write-Host "(skip regression)" -ForegroundColor DarkGray
}

Run-Step 'economy data (csv -> json + distribution)' {
	python .\tools\build_economy.py --strict
}

Run-Step 'dialogue lines (csv -> json)' {
	python .\tools\build_lines.py --strict
}

Run-Step 'windows package' {
	python .\tools\rebuild_windows_package.py
}

Run-Step 'web package' {
	python .\tools\build_web_package.py
}

if (-not $SkipCaptures) {
	Run-Step "captures: $Groups" {
		$list = @($Groups -split ',' | ForEach-Object { $_.Trim() } |
			Where-Object { $_ -ne '' })
		foreach ($g in $list) {
			Write-Host "  capture: $g" -ForegroundColor DarkGray
			python .\tools\capture_all.py $g
			if ($LASTEXITCODE -ne 0) { throw "capture_all failed for group '$g'" }
		}
	}
	Run-Step 'strata atlas' {
		python .\tools\capture_strata.py
	}
} else {
	Write-Host "(skip captures)" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "==== SUMMARY ====" -ForegroundColor Yellow
$results | ForEach-Object {
	$mark = if ($_.Ok) { 'OK  ' } else { 'FAIL' }
	$color = if ($_.Ok) { 'Gray' } else { 'Red' }
	Write-Host ("  {0} {1,-24} {2,7:N1}s" -f $mark, $_.Step, $_.Sec) -ForegroundColor $color
}

$failed = $results | Where-Object { -not $_.Ok }
if ($failed) {
	Write-Host "BUILD FAILED" -ForegroundColor Red
	exit 1
}
Write-Host "BUILD OK — artifacts under deliverables/ (not synced to git)" -ForegroundColor Green
