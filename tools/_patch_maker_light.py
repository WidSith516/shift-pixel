import pathlib

p = pathlib.Path(r"D:\shift-pixel\maker_project\shift_habitat\main.lua")
s = p.read_text(encoding="utf-8")
orig = s

# ── 1. Zone：IBL 缺件时用环境色补足，否则 PBR 只剩灰阶轮廓 ──
old = '''    zone.ambientColor = Color(0.30, 0.33, 0.33)
    zone.fogColor = Color(0.09, 0.12, 0.13)
    zone.depthFogStart = 90.0
    zone.depthFogEnd = 260.0'''
new = '''    -- 引擎默认向 Cube/Day/DaySpecularHDR.dds 取 IBL，但运行时缺这一份资源
    -- （Res.pak 里只有 *_QualityLow 的 2D 条纹图，不是可直接用的 cubemap）。
    -- 缺 IBL 时 PBR 漫反射会压成一档灰阶，房间看起来一样。
    -- 这里把环境色抬高并分层给色，让房间在没有 IBL 的情况下仍能区分开。
    zone.ambientColor = Color(0.46, 0.50, 0.50)
    zone.fogColor = Color(0.09, 0.12, 0.13)
    zone.depthFogStart = 90.0
    zone.depthFogEnd = 260.0'''
assert old in s
s = s.replace(old, new, 1)

# ── 2. 补三盏点光，分别照一层公共区 / 二层私室 / 走廊交汇 ──
old2 = '''    fill.lightType = LIGHT_DIRECTIONAL
    fill.color = Color(0.30, 0.37, 0.44)
    fill.castShadows = false
end'''
new2 = '''    fill.lightType = LIGHT_DIRECTIONAL
    fill.color = Color(0.42, 0.50, 0.58)
    fill.castShadows = false

    -- 三层补光：没有 IBL 时，靠位置明确的点光把楼层与区域拉开。
    -- 坐标与 room_graph 的 Y=(floor-1)*3.6 一致。
    local spots = {
        { name = "F1CourtLight",  pos = Vector3(0,    4.2, 0),    color = Color(0.62, 0.68, 0.62), range = 46.0 },
        { name = "F1LaneLight",   pos = Vector3(-14,  4.2, 9.0),  color = Color(0.58, 0.64, 0.68), range = 40.0 },
        { name = "F2RingLight",   pos = Vector3(0,    8.0, 12.0), color = Color(0.70, 0.66, 0.56), range = 42.0 },
        { name = "F2PrivLight",   pos = Vector3(-16,  8.0, -12.0), color = Color(0.56, 0.62, 0.72), range = 34.0 },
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

p.write_text(s, encoding="utf-8")
print("main.lua lighting patched, delta:", len(s) - orig)