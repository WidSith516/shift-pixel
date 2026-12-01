import pathlib

p = pathlib.Path(r"D:\shift-pixel\tools\gen\main.lua.txt")
s = p.read_text(encoding="utf-8")
orig = len(s)

old = '''    zone.ambientColor = Color(0.30, 0.33, 0.33)'''
new = '''    -- The engine asks for Cube/Day/DaySpecularHDR.dds as IBL, but that cubemap is
    -- missing at runtime (Res.pak only has a 2D *_QualityLow strip). Without IBL the
    -- PBR diffuse collapses into one grey band and every room looks the same, so the
    -- ambient colour and the four point lights below do the floor/zone separation.
    zone.ambientColor = Color(0.46, 0.50, 0.50)'''
assert old in s
s = s.replace(old, new, 1)

old2 = '''    fill.lightType = LIGHT_DIRECTIONAL
    fill.color = Color(0.30, 0.37, 0.44)
    fill.castShadows = false
end'''
new2 = '''    fill.lightType = LIGHT_DIRECTIONAL
    fill.color = Color(0.42, 0.50, 0.58)
    fill.castShadows = false

    -- Positional fill lights. Y follows the room graph rule Y=(floor-1)*3.6.
    local spots = {
        { name = "F1CourtLight", pos = Vector3(0, 4.2, 0), color = Color(0.62, 0.68, 0.62), range = 46.0 },
        { name = "F1LaneLight", pos = Vector3(-14, 4.2, 9.0), color = Color(0.58, 0.64, 0.68), range = 40.0 },
        { name = "F2RingLight", pos = Vector3(0, 8.0, 12.0), color = Color(0.70, 0.66, 0.56), range = 42.0 },
        { name = "F2PrivLight", pos = Vector3(-16, 8.0, -12.0), color = Color(0.56, 0.62, 0.72), range = 34.0 },
    }
    for _, spec in ipairs(spots) do
        local node = scene_:CreateChild(spec.name)
        node.position = spec.pos
        local light = node:CreateComponent("Light")
        light.lightType = LIGHT_POINT
        light.color = spec.color
        light.range = spec.range
        light.brightness = 1.35
        light.castShadows = false
    end
end'''
assert old2 in s
s = s.replace(old2, new2, 1)

non_ascii = [c for c in s if ord(c) > 0x7E]
assert not non_ascii, non_ascii[:5]
p.write_text(s, encoding="utf-8")
print("template patched, delta:", len(s) - orig)