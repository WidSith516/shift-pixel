import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\test_runner.gd")
s = p.read_text(encoding="utf-8")

# 人数不再固定 6：默认走 balance.json 的 resident_count（8，与 PCG 契约一致）。
s = s.replace(
    'var a = SIM.new()\n\ta.new_game(24680)\n\tcheck(a.state.residents.size()==6,"开局生成六名居民兼任岗位")',
    'var a = SIM.new()\n\ta.new_game(24680)\n'
    '\t# 人数由配置/剧本决定（默认 8，与 PCG 契约 resident_count 对齐），不再写死 6。\n'
    '\tvar expect_n: int = int(a.config.get("resident_count", 8))\n'
    '\tcheck(a.state.residents.size()==expect_n,"开局按配置生成居民：%d 人" % expect_n)',
    1)

s = s.replace(
    'check(a.state.relationships.size()==6,"关系状态跨段保留")',
    'check(a.state.relationships.size()==expect_n,"关系状态跨段保留")',
    1)

s = s.replace(
    'check(a.state.residents.size()==6,"居民安排的岗位并未创建第二套工作人员人口")',
    'check(a.state.residents.size()==expect_n,"居民安排的岗位并未创建第二套工作人员人口")',
    1)

# 报告条数下限也随之调整（原来 >=6 是按 6 人写的）
s = s.replace(
    'check(a.state.phase=="review" and report.reports.size()>=6,"执行产出有限的多来源报告")',
    'check(a.state.phase=="review" and report.reports.size()>=expect_n,"执行产出有限的多来源报告")',
    1)

p.write_text(s, encoding="utf-8")
print("test_runner de-hardcoded")

# 全项目里还有没有别处假设 6 人
import re
hits = []
for f in pathlib.Path(r"D:\shift-pixel\prototype").rglob("*.gd"):
    t = f.read_text(encoding="utf-8", errors="replace")
    for i, line in enumerate(t.splitlines(), 1):
        if re.search(r"residents\.size\(\)\s*==\s*6|size\(\)\s*==\s*6\b", line):
            hits.append(f"{f.name}:{i}: {line.strip()}")
print("remaining ==6 assertions:")
for h in hits:
    print("  ", h)