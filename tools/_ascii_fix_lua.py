import pathlib

p = pathlib.Path(r"D:\shift-pixel\maker_project\shift_habitat\main.lua")
b = p.read_bytes()
lines = b.split(b"\n")
out = []
for line in lines:
    if any(c > 127 for c in line):
        stripped = line.strip()
        if stripped.startswith(b"--"):
            # Maker/UrhoX 的 Lua 加载器不接受 UTF-8 中文（会解成 ? 并打断解析），
            # 源码必须保持 ASCII。注释改成英文，语义不变。
            out.append(b"    -- See docs/30-maker: IBL cubemap is missing at runtime, so ambient and")
            out.append(b"    -- four point lights carry the floor/zone separation instead.")
        else:
            out.append(line)
        continue
    out.append(line)
p.write_bytes(b"\n".join(out))

b2 = p.read_bytes()
print("non-ascii now:", sum(1 for c in b2 if c > 127), "bytes:", len(b2))