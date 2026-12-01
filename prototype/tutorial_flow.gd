extends RefCounted
signal changed

## Legacy eight-step flow remains available to automated gameplay probes.
const STEPS := [
	{"title":"01 先认识一个人","body":"在名单或现场选择一位居民。看清此刻的行动，再决定下一步。","event":"select_person","tab":"场景","target":"居民"},
	{"title":"02 沿角色环提出安排","body":"按住居民并拖到安排，再拖到一个任务后松开。愿意尝试不等于保证完成。","event":"assign","tab":"场景","target":"轮盘安排"},
	{"title":"03 设定领取窗口","body":"在调度中选择统一、错峰或代领。窗口会改变可达性和时间代价。","event":"route","tab":"场景","target":"调度里的领取窗口"},
	{"title":"04 让这一段继续","body":"开始本段后，观察移动、等待与未完成的行动。你可以暂停或调速。","event":"execute","tab":"场景","target":"开始本段"},
	{"title":"05 读现场记录","body":"看清发生了什么、记录来自哪里、还有什么未知，再决定是否介入。","event":"inspect_event","tab":"事件","target":"事件列表"},
	{"title":"06 展开一条经历","body":"从居民材料中展开一个来源分支。图谱展示已记录的联系，不替任何人下诊断。","event":"inspect_graph","tab":"人物","target":"分形经验图谱"},
	{"title":"07 对照几种说法","body":"核对居民自述、现场观察与机构记录。它们可能互相矛盾。","event":"inspect_report","tab":"报告","target":"本段证词"},
	{"title":"08 把结果交下去","body":"读完本段结果再交接。物资、疲劳、关系与未处理事项会进入下一段。","event":"next","tab":"报告","target":"进入下一段"},
]

## Full 15-20 minute campaign: inspect, act, observe, then make open decisions.
const CAMPAIGN_STEPS := [
	{"event":"select_person","tab":"场景","target":"居民名单"},
	{"event":"inspect_person","tab":"场景","target":"居民检查器"},
	{"event":"assign","tab":"场景","target":"主要安排"},
	{"event":"resources","tab":"场景","target":"物资入口"},
	{"event":"open_toolbox","tab":"场景","target":"工具箱"},
	{"event":"inspect_facilities","tab":"场景","target":"管理工具"},
	{"event":"route","tab":"场景","target":"调度里的领取窗口"},
	{"event":"execute","tab":"场景","target":"开始本段"},
	{"event":"review_feedback","tab":"报告","target":"本段报告"},
	{"event":"inspect_event","tab":"事件","target":"事件列表"},
	{"event":"respond_event","tab":"事件","target":"事件回应"},
	{"event":"next","tab":"报告","target":"进入下一段"},
	{"event":"open_dispatch","tab":"场景","target":"打开调度"},
	{"event":"ack_open_plan","tab":"场景","target":"调度安排"},
	{"event":"execute","tab":"场景","target":"开始本段"},
	{"event":"review_feedback","tab":"报告","target":"本段报告"},
	{"event":"next","tab":"报告","target":"进入下一段"},
	{"event":"open_dispatch","tab":"场景","target":"打开调度"},
	{"event":"ack_open_plan","tab":"场景","target":"调度安排"},
	{"event":"execute","tab":"场景","target":"开始本段"},
	{"event":"inspect_report","tab":"报告","target":"核对材料来源"},
	{"event":"finish_tutorial","tab":"报告","target":"完成教学"},
]

var step := 0
var enabled := true
var completed := false
var campaign_mode := false
var mandatory := false
var assignment_changes: Dictionary = {}
var target_override := ""
var _active_steps: Array = STEPS

func configure_mode(is_campaign: bool, for_test: bool = false) -> void:
	campaign_mode = is_campaign
	mandatory = is_campaign
	_active_steps = CAMPAIGN_STEPS if is_campaign else STEPS
	enabled = is_campaign or for_test
	step = 0
	completed = false
	assignment_changes.clear()
	changed.emit()

func steps() -> Array:
	return _active_steps

func accept(event_name: String) -> bool:
	if not enabled or completed or step >= _active_steps.size():
		return false
	var current_step: Dictionary = _active_steps[step]
	if event_name != str(current_step.get("event", "")):
		return false
	if event_name == "ack_open_plan" and assignment_changes.size() < 2:
		return false
	step += 1
	target_override = ""
	assignment_changes.clear()
	completed = step >= _active_steps.size()
	changed.emit()
	return true

func record_assignment(resident_id: String) -> void:
	if not campaign_mode or completed or step >= _active_steps.size():
		return
	if str(_active_steps[step].get("event", "")) != "ack_open_plan":
		return
	if not resident_id.is_empty():
		assignment_changes[resident_id] = true
	changed.emit()

func can_advance() -> bool:
	if completed or step >= _active_steps.size():
		return false
	var event_name := str(_active_steps[step].get("event", ""))
	if event_name == "ack_open_plan":
		return assignment_changes.size() >= 2
	return event_name == "finish_tutorial"

func is_ack_step() -> bool:
	if step < 0 or step >= _active_steps.size():
		return false
	return str(_active_steps[step].get("event", "")) in ["ack_open_plan", "finish_tutorial"]

func skip() -> void:
	if mandatory:
		return
	enabled = false
	changed.emit()

func restart() -> void:
	step = 0
	enabled = true
	completed = false
	assignment_changes.clear()
	target_override = ""
	changed.emit()

func payload() -> Dictionary:
	return {"step": step, "enabled": enabled, "completed": completed, "campaign_mode": campaign_mode}

func restore(data: Dictionary) -> void:
	campaign_mode = bool(data.get("campaign_mode", campaign_mode))
	_active_steps = CAMPAIGN_STEPS if campaign_mode else STEPS
	mandatory = campaign_mode
	step = clampi(int(data.get("step", 0)), 0, _active_steps.size())
	enabled = bool(data.get("enabled", true))
	completed = step >= _active_steps.size()
	assignment_changes.clear()
	target_override = ""
	changed.emit()

func current() -> Dictionary:
	if step < 0 or step >= _active_steps.size():
		return {}
	return _active_steps[step]

func current_tab() -> String:
	return str(current().get("tab", ""))

func set_target_override(target: String) -> void:
	target_override = target
	changed.emit()

func current_target() -> String:
	if not target_override.is_empty():
		return target_override
	return str(current().get("target", ""))

func progress() -> Vector2i:
	return Vector2i(step, _active_steps.size())
