import pathlib, subprocess, os

stage = pathlib.Path(os.environ["TEMP"]) / "shift_full_push"
removed = []

for p in stage.glob("*.md"):
    if p.name.lower() != "readme.md":
        p.unlink()
        removed.append(str(p.relative_to(stage)))

for p in (stage / "deliverables").glob("*.md"):
    p.unlink()
    removed.append(str(p.relative_to(stage)))

print("removed", len(removed))
for r in removed:
    print(" -", r)
