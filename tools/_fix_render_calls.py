import pathlib

p = pathlib.Path(r"D:\shift-pixel\prototype\tests\voxel_graph_render.gd")
s = p.read_text(encoding="utf-8")
lines = s.splitlines()
out = []
i = 0
while i < len(lines):
    l = lines[i]
    if "view.apply_profile({\"nucleus\": 3" in l:
        # 生长序列：关系主导
        out.append('\t\tview.apply_graph(SPEC.new().build(_data_for_dom(3, [0.5, 0.45, 0.4, 1.0], "calm")))')
        j = i
        while j < len(lines) and not lines[j].rstrip().endswith("})"):
            j += 1
        i = j + 1
        continue
    if "view.apply_profile({\"nucleus\": 1" in l:
        out.append('\t\tview.apply_graph(SPEC.new().build(_data_for_dom(1, [0.5, 0.9, 0.5, 0.6], "calm")))')
        j = i
        while j < len(lines) and not lines[j].rstrip().endswith("})"):
            j += 1
        i = j + 1
        continue
    out.append(l)
    i += 1
p.write_text("\n".join(out) + "\n", encoding="utf-8")
print("remaining apply_profile:", sum(1 for l in out if "apply_profile" in l))