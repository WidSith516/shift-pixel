import io, json, os, sys
sys.path.insert(0, r"tools")
import gen_icons as G
style = json.load(io.open(r"tools/collectible_manifest.json", encoding="utf-8"))["_style"]
key = G.load_key()
fixes = {
 "med_kit": "a dented olive-drab military medical tin with a faded white cross stencilled on the lid, latch open, a strip of pills visible inside, weathered and dusty",
 "scrap_wire": "a coil of stripped copper wire with dull oxidised strands and frayed grey insulation, tarnished not shiny",
}
for k, subj in fixes.items():
    d = os.path.join("deliverables", "icons_collect")
    p = os.path.join(d, k + ".png")
    if os.path.exists(p):
        os.remove(p)
    G.generate_one(k, subj, style, d, "1024x1024", key)
print("regenerated 2")
