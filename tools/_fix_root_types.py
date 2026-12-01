import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\psyche_root_layout.gd")
s = p.read_text(encoding="utf-8")

# FACTORS[i] 返回 Variant，导致 f/fac/fac2 推断失败。显式标注 String。
repl = [
    ("\t\tvar f := FACTORS[i]", '\t\tvar f: String = FACTORS[i]'),
    ("\t\tvar fac := FACTORS[dim % FACTORS.size()]", '\t\tvar fac: String = FACTORS[dim % FACTORS.size()]'),
    ("\t\tvar fac2 := FACTORS[dim2 % FACTORS.size()]", '\t\tvar fac2: String = FACTORS[dim2 % FACTORS.size()]'),
    ("\t\tvar da := clampi(int(rr.get(\"dim_a\", 0)), 0, 5) % FACTORS.size()",
     "\t\tvar da: int = clampi(int(rr.get(\"dim_a\", 0)), 0, 5) % FACTORS.size()"),
    ("\t\tvar db := clampi(int(rr.get(\"dim_b\", 2)), 0, 5) % FACTORS.size()",
     "\t\tvar db: int = clampi(int(rr.get(\"dim_b\", 2)), 0, 5) % FACTORS.size()"),
]
for old, new in repl:
    if old in s:
        s = s.replace(old, new)
        print("fixed:", old.strip()[:50])
p.write_text(s, encoding="utf-8")
print("done")
