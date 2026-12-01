import pathlib

# runtime_acceptance_v3：把写死的 6 改成跟随实际名单
p = pathlib.Path(r"D:\shift-pixel\prototype\runtime_acceptance_v3.gd")
s = p.read_text(encoding="utf-8")

s = s.replace(
    'check(app.world.runtime==app.ecology and app.world.people.size()==6,"six_live_selectable_actors")',
    '# 人数由剧本/工厂决定，不再假设恰好 6 人。断言：场上人数 == 名单人数，且 >= 5。\n'
    ' var roster_n:int=app.sim.state.residents.size()\n'
    ' check(app.world.runtime==app.ecology and app.world.people.size()==roster_n and roster_n>=5,\n'
    '  "live_selectable_actors:%d" % roster_n)',
    1)

s = s.replace(
    'check(app.ecology.frames.size()>50 and app.sim.state.scene_tracks.size()==6,"trajectories_and_replay_frames_persist")',
    'check(app.ecology.frames.size()>50 and app.sim.state.scene_tracks.size()==roster_n,"trajectories_and_replay_frames_persist")',
    1)

p.write_text(s, encoding="utf-8")
print("acceptance patched")

# runtime_smoke：同样改成跟随名单
p2 = pathlib.Path(r"D:\shift-pixel\prototype\runtime_smoke.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace(
    'check(main.sim.state.residents.size()==6,"six_resident_workers")',
    'check(main.sim.state.residents.size()>=5,"resident_workers:%d" % main.sim.state.residents.size())',
    1)
p2.write_text(s2, encoding="utf-8")
print("runtime_smoke patched")