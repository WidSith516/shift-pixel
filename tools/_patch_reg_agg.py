import pathlib
p = pathlib.Path(r"D:\shift-pixel\tools\run_regression.ps1")
s = p.read_text(encoding="utf-8-sig")
old = '''$totalPass = ($results | Measure-Object -Property passes -Sum).Sum
$totalFail = ($results | Measure-Object -Property failures -Sum).Sum'''
new = '''# 注意：$results 元素是 [ordered] 字典，Measure-Object -Property 取不到键，必须手动累加。
$totalPass = 0
$totalFail = 0
foreach ($r in $results) {
    if ($null -ne $r['passes']) { $totalPass += [int]$r['passes'] }
    if ($null -ne $r['failures']) { $totalFail += [int]$r['failures'] }
}'''
assert old in s
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8-sig")
print("patched aggregation")
