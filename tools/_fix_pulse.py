from pathlib import Path
# 1) game_feel 的 pulse 加 at 字段
p = Path(r"D:\shift-pixel\prototype\game_feel.gd")
s = p.read_text(encoding="utf-8")
s = s.replace('''	return {
		"kind": KIND_SHORTAGE,
		"resource": kind,''', '''	return {
		"at": 0.0,
		"kind": KIND_SHORTAGE,
		"resource": kind,''')
s = s.replace('''	return {
		"kind": KIND_REFUSE,
		"text": "%s：%s" % [name, utterance],''', '''	return {
		"at": 0.0,
		"kind": KIND_REFUSE,
		"text": "%s：%s" % [name, utterance],''')
p.write_text(s, encoding="utf-8")
print("game_feel patched")

# 2) feedback_player 的 play 排序容错
p2 = Path(r"D:\shift-pixel\prototype\feedback_player.gd")
s2 = p2.read_text(encoding="utf-8")
s2 = s2.replace('	_queue.sort_custom(func(a, b): return float(a.at) < float(b.at))',
                '	_queue.sort_custom(func(a, b): return float(a.get("at", 0.0)) < float(b.get("at", 0.0)))')
s2 = s2.replace('	while not _queue.is_empty() and float(_queue[0].at) <= _elapsed:',
                '	while not _queue.is_empty() and float(_queue[0].get("at", 0.0)) <= _elapsed:')
p2.write_text(s2, encoding="utf-8")
print("feedback_player patched")
