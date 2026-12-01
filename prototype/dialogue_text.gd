extends RefCounted
## 覆写字段的渲染：把台词里的 {slot} 换成实际值，并给出三种表示。
##
## 需求（用户确认）：
##   · 兼容富文本 —— 台词本身可能带 BBCode，必须只转义原文、不转义我们插入的标记
##   · 下划线 —— 玩家能看出"这个词是被填进去的"，而不是原文
##   · tooltip —— 悬停能看到这个槽位为什么填成这样
##
## 实现方式：槽位渲染成 [url=slot:NAME][u]VALUE[/u][/url]。
##   url  给 RichTextLabel 的 meta_hover_started 提供载荷
##   [u]  视觉下划线
##   VALUE 由调用方解析，并做 BBCode 转义（防止角色名里的 [ 破坏排版）

const SLOTS := {
	"need": "需求",
	"stressor": "压力源",
	"goal": "目标",
	"object": "物件",
	"other": "在意的人",
	"event": "事件",
	"behaviour": "行为",
}

## BBCode 转义：只处理会被解析的方括号，并保留换行
static func escape_bbcode(s: String) -> String:
	return s.replace("[", "[lb]")


## 给 tooltip 与探针用的解释文本
static func explain(slot: String, value: String) -> String:
	var label := str(SLOTS.get(slot, slot))
	return "%s：%s" % [label, value]


## 把一句台词渲染成 BBCode。
## values: {"need": "...", ...}。缺失的槽位保留原样并记进 missing。
static func render(line: String, values: Dictionary) -> Dictionary:
	var out := ""
	var used: Array = []
	var missing: Array = []
	var i := 0
	var n := line.length()
	while i < n:
		var ch := line.substr(i, 1)
		if ch == "{" :
			var close := line.find("}", i)
			if close > i:
				var slot := line.substr(i + 1, close - i - 1)
				if SLOTS.has(slot):
					var val := str(values.get(slot, ""))
					if val == "":
						missing.append(slot)
						out += "{" + slot + "}"
					else:
						var vis := escape_bbcode(val)
						var url := "slot:%s:%s" % [slot, val]
						out += "[url=%s][u]%s[/u][/url]" % [url, vis]
						used.append({"slot": slot, "value": val,
							"label": str(SLOTS[slot])})
					i = close + 1
					continue
		out += ch
		i += 1
	return {"bbcode": out, "used": used, "missing": missing}


## 从 url 载荷还原 tooltip 文案；不是槽位 url 时返回空串
static func tooltip_for(url: String) -> String:
	if not url.begins_with("slot:"):
		return ""
	var rest := url.substr(5)
	var sep := rest.find(":")
	if sep <= 0:
		return ""
	var slot := rest.substr(0, sep)
	var value := rest.substr(sep + 1)
	return explain(slot, value)


## 纯文本版（用于记录归档、探针比对、日志）
static func plain(line: String, values: Dictionary) -> String:
	var bb := str(render(line, values)["bbcode"])
	var out := ""
	var i := 0
	while i < bb.length():
		var ch := bb.substr(i, 1)
		if ch == "[":
			var close := bb.find("]", i)
			if close > i:
				var tag := bb.substr(i + 1, close - i - 1)
				# 自己加的标记一律剥掉；作者写的标签原样保留
				if tag == "u" or tag.begins_with("/") or tag.begins_with("url="):
					i = close + 1
					continue
				out += bb.substr(i, close - i + 1)
				i = close + 1
				continue
		out += ch
		i += 1
	return out.replace("[lb]", "[")
