<#
.SYNOPSIS
    统一回归跑批：逐个运行 Godot headless 探针，收集 SUMMARY 行并写出机器可读报告。

.DESCRIPTION
    背景：项目里的探针散落在 prototype/tests/，此前靠临时 .tmp_*.log 手工收集，
    结果无法复现也无法对比。本脚本是唯一入口：

      pwsh -File tools\run_regression.ps1            # 默认 120s/项
      pwsh -File tools\run_regression.ps1 -TimeoutSec 300

    产物：
      deliverables\regression\<test>.log / <test>.err.log
      deliverables\regression\regression_summary.json
      deliverables\regression\regression_summary.md
#>
[CmdletBinding()]
param(
    [int]$TimeoutSec = 150,
    [string]$Godot = 'D:\saint_ruin\tools\godot\godot_console.exe',
    [string]$Project = 'D:\shift-pixel\prototype',
    [string]$OutDir = 'D:\shift-pixel\deliverables\regression',
    [string[]]$Only = @()
)

$ErrorActionPreference = 'Stop'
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

# 参与回归的探针（顺序 = 依赖顺序：底层数据 → 系统 → 界面 → 闭环）
$tests = @(
    'test_runner', 'room_graph_probe', 'phase2_property_sweep',
    'asset_library_probe', 'voxel_detail_probe', 'resource_probe', 'survival_probe',
    'role_system_probe', 'observation_probe', 'voice_probe', 'visibility_probe',
    'defense_probe', 'cooperation_probe', 'collapse_probe', 'comorbidity_probe',
    'disorder_social_probe', 'social_memory_probe', 'psyche_graph_probe',
    'persona_probe', 'dynamic_response_probe', 'emergence_probe', 'economy_probe',
    'decision_v2_probe', 'entry_chain_probe', 'entry_ui_probe', 'tab_layout_probe',
    'panels_probe', 'cooperation_panel_probe', 'psyche_panel_probe', 'external_probe',
    'feedback_probe', 'game_feel_probe', 'pbr_probe', 'fixtures_probe',
    'ui_regression_probe', 'events_ui_probe', 'world_systems_probe', 'maker_assets_probe', 'voxel_body_probe', 'avatar_detail_probe', 'rig_probe', 'avatar_render_probe', 'fractal_shader_probe', 'voxel_graph_probe', 'graph_spec_probe', 'graph_3d_probe', 'root_graph_probe', 'pcg_v4_probe', 'pcg_v5_probe', 'pcg_habitat_probe', 'activation_zone_probe',
 'avatar_variety_probe', 'observation_link_probe', 'body_variety_probe', 'anatomy_v3_probe', 'look_v4_probe', 'face_v5_probe', 'age_face_probe', 'hair_design_probe', 'hair_coverage_probe', 'expression_hair_probe', 'assembly_probe', 'floor_view_probe', 'dock_board_probe', 'resource_drawer_probe', 'passing_probe', 'sticker_probe', 'startup_chain_probe', 'economy_loop_probe', 'session_probe', 'inference_probe', 'subjective_probe', 'talk_probe', 'dialogue_text_probe', 'composer_probe', 'driver_probe', 'appraisal_probe', 'env_chain_probe', 'bench_probe', 'bench_ui_probe', 'pickup_probe', 'relation_probe', 'world_event_probe', 'persona_card_probe', 'scene_prompt_probe', 'gen_params_probe', 'reveal_probe', 'talk_reveal_probe', 'strata_layout_probe', 'strata_view_probe', 'strata_panel_probe', 'guide_flow_probe', 'data_dock_probe', 'moss_audit_probe', 'closed_loop_probe'
)
if ($Only.Count -gt 0) { $tests = $tests | Where-Object { $Only -contains $_ } }

$results = @()
foreach ($t in $tests) {
    $script = "res://tests/$t.gd"
    $out = Join-Path $OutDir "$t.log"
    $err = Join-Path $OutDir "$t.err.log"
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $p = Start-Process -FilePath $Godot `
        -ArgumentList @('--headless', '--path', $Project, '--script', $script) `
        -RedirectStandardOutput $out -RedirectStandardError $err -PassThru -NoNewWindow
    $timedOut = $false
    if (-not $p.WaitForExit($TimeoutSec * 1000)) {
        $timedOut = $true
        try { $p.Kill($true) } catch { }
        try { $p.WaitForExit(10000) } catch { }
    }
    $sw.Stop()
    $text = (Read-Shared $out) + "`n" + (Read-Shared $err)
    $line = ($text -split "`r?`n" | Where-Object { $_ -match 'SUMMARY \|' } | Select-Object -Last 1)
    $passes = $null; $fails = $null
    if ($line -match 'passes=(\d+)[^\d]+failures=(\d+)') {
        $passes = [int]$Matches[1]; $fails = [int]$Matches[2]
    } elseif ($line -match 'passed=(\d+)[^\d]+failed=(\d+)') {
        $passes = [int]$Matches[1]; $fails = [int]$Matches[2]
    } elseif ($line -match 'seeds=(\d+)[^\d]+unique_signatures=(\d+)[^\d]+failures=(\d+)') {
        $passes = [int]$Matches[1]; $fails = [int]$Matches[3]
    }
    $status = if ($timedOut) { 'timeout' } elseif ($null -eq $passes) { 'no-summary' } elseif ($fails -gt 0) { 'fail' } else { 'pass' }
    $results += [ordered]@{
        test = $t; status = $status; passes = $passes; failures = $fails
        seconds = [math]::Round($sw.Elapsed.TotalSeconds, 1); summary = "$line".Trim()
    }
    Write-Host ("{0,-26} {1,-10} {2,5} pass / {3,3} fail  {4,6}s" -f $t, $status, $passes, $fails, [math]::Round($sw.Elapsed.TotalSeconds, 1))
}

# 注意：$results 元素是 [ordered] 字典，Measure-Object -Property 取不到键，必须手动累加。
$totalPass = 0
$totalFail = 0
foreach ($r in $results) {
    if ($null -ne $r['passes']) { $totalPass += [int]$r['passes'] }
    if ($null -ne $r['failures']) { $totalFail += [int]$r['failures'] }
}
$bad = @($results | Where-Object { $_.status -ne 'pass' })

$payload = [ordered]@{
    generated_at = (Get-Date -Format 'yyyy-MM-ddTHH:mm:sszzz')
    godot = $Godot
    project = $Project
    tests = $results.Count
    total_passes = $totalPass
    total_failures = $totalFail
    not_passing = @($bad | ForEach-Object { $_.test })
    results = $results
}
$json = Join-Path $OutDir 'regression_summary.json'
$payload | ConvertTo-Json -Depth 6 | Set-Content -Path $json -Encoding UTF8

$md = New-Object System.Collections.Generic.List[string]
$md.Add('# 回归结果')
$md.Add('')
$md.Add(('- 生成时间：{0}' -f $payload.generated_at))
$md.Add(('- 探针：{0} 个，断言 {1} 项，失败 {2} 项' -f $payload.tests, $payload.total_passes, $payload.total_failures))
$md.Add('')
$md.Add('| 探针 | 状态 | 通过 | 失败 | 用时(s) |')
$md.Add('| --- | --- | --- | --- | --- |')
foreach ($r in $results) { $md.Add(('| {0} | {1} | {2} | {3} | {4} |' -f $r.test, $r.status, $r.passes, $r.failures, $r.seconds)) }
$md | Set-Content -Path (Join-Path $OutDir 'regression_summary.md') -Encoding UTF8

Write-Host ''
Write-Host ("TOTAL: {0} tests, {1} passes, {2} failures" -f $results.Count, $totalPass, $totalFail)
if ($bad.Count -gt 0) { Write-Host ("NOT PASSING: " + (($bad | ForEach-Object { $_.test }) -join ', ')) }
