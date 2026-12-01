from __future__ import annotations

import difflib
import hashlib
import zipfile
from pathlib import Path

ROOT = Path(r"D:\shift-pixel")
SOURCE = ROOT / "prototype" / "game_shell.gd"
BASELINE_BUNDLE = ROOT / "deliverables" / "ExhaustionLine_source_20261130_final.bundle"
BASELINE_ENTRY = "ExhaustionLine/prototype/game_shell.gd"
BACKUP = ROOT / "deliverables" / "log_phase2" / "game_shell_pre_manual_repair.gd"
MANUAL_REPAIRS: dict[int, str] = {
    407: ' resource_card.set_meta("tutorial_id","物资入口")',
    480: '  var duty:=_button(_tr("ui.nav.value_desk", "值班台"),_go_duty_tab)',
    481: '  duty.tooltip_text=_tr("ui.nav.duty_hint", "回到主场景 / 当前段执行");presence_rail.add_child(duty)',
    484: '  var tools:=_button(_tr("ui.nav.toolbox", "工具箱"),_show_toolbox_window)',
    485: '  tools.tooltip_text=_tr("ui.nav.toolbox_hint", "事件、记录、设施和管理工具");tools.set_meta("tutorial_id","工具箱");presence_rail.add_child(tools)',
    507: '   b.set_meta("tutorial_id","居民名单")',
    528: '   _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))',
    535: '  _notify("工具窗已达到3个；请先关闭或收纳一个窗口。")',
    595: '   inspector.set_meta("tutorial_id","居民检查器")',
    615: '  task.set_meta("tutorial_id","主要安排")',
    627: '  _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))',
    712: '  var toolbox:=_tool_window("toolbox",_tr("ui.window.toolbox", "工具箱 · 事务 / 记录 / 管理"),Vector2(190,118),Vector2(450,500),_build_toolbox)',
    721: '  facilities_button.set_meta("tutorial_id","管理工具")',
    754: ' _tool_window("inventory_tool",_tr("ui.window.supply_pressure", "资源压力 · 预计消耗"),Vector2(170,120),Vector2(430,360),_build_inventory_tool)',
    760: ' col.add_child(_wrap(_tr("ui.inventory.preview_note","资源卡只做预读，不替代物资账。结算仍以实际库存和生存规则为准。"),12,C.muted))',
    761: ' col.add_child(_wrap(_tr("tutorial.campaign.resource_compare", "登记 饭%d / 水%d · 可用 饭%d / 水%d\\n预计安全线 饭%d 段 / 水%d 段") % [int(registered.get("food",0)),int(registered.get("water",0)),int(actual.get("food",actual.get("processed_food",0))),int(actual.get("water",0)),int(brief.get("food_runway",0)),int(brief.get("water_runway",0))],15,C.text))',
    764: ' full.set_meta("tutorial_id","打开完整物资账")',
    825: '  var management:=_tool_window("management_tool",_tr("ui.window.management", "管理 · 设施与门禁"),Vector2(840,120),Vector2(460,420),_build_management_tool)',
    830: '  col.add_child(_wrap(_tr("ui.management.live_hint","设施和门禁只在规划阶段修改；执行中的路径会继续按真实状态核对。"),13,C.muted))',
    832: '  access_button.set_meta("tutorial_id","设施权限")',
    942: ' event_list=ItemList.new();event_list.set_meta("tutorial_id","事件列表");event_list.size_flags_vertical=SIZE_EXPAND_FILL;event_list.custom_minimum_size=Vector2(320,320)',
    962: '  _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))',
    1050: '  var cause:=_tr("tutorial.conflict.cause", "") if training_event else str(ev.get("cause","设施状态或居民关系越过了阈值。"))',
    1051: '  var decision:=_tr("tutorial.conflict.decision", "") if training_event else str(ev.get("decision_hint","选择一种回应；结果会写回下一段状态。"))',
    1054: '  event_detail.text=event_template % [event_label,situation,_tr("ui.events.cause","相关条件"),cause,_tr("ui.events.action","可以采取的回应"),decision,_tr("ui.events.source","记录来源："),source,_tr("ui.events.limit","尚不能说明："),limit]',
    1066: '   b.tooltip_text=response_preview+"\\n"+_response_text(resp,"desc",str(resp.get("desc","")))+"\\n"+_tr("ui.event.response.cost","代价：")+_response_text(resp,"risk",str(resp.get("risk","")))',
    1067: '   b.set_meta("tutorial_id","事件回应")',
    1108: ' _notify("你说了自己的话，它被记成一次具体的应对。")',
    1757: '  _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))',
    1790: ' next_button=_button(_tr("ui.shift.next_review", "读完报告 · 进入下一段 →"),_next_segment);next_button.set_meta("tutorial_id","进入下一段");next_button.custom_minimum_size.x=140;row.add_child(next_button)',
    1898: ' var text := str(result.get("text","")).strip_edges().replace("[", "［").replace("]", "］")',
    1983: ' sources_button.set_meta("tutorial_id","核对材料来源")',
    1986: ' draft_button.tooltip_text="使用本机文本模型，根据本段登记与岗位回执生成草稿。"',
    1993: ' report_list=ItemList.new();report_list.set_meta("tutorial_id","本段报告");report_list.size_flags_vertical=SIZE_EXPAND_FILL;left.add_child(report_list)',
    2090: ' next_button.text=_tr("ui.shift.ending", "查看终局 →") if sim.state.finished else _tr("ui.shift.next", "进入下一段 →")',
    2274: '  _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))',
    2298: '  var access_label := "需要授权" if row.access == "permission" else "公共区域"',
    2299: '  site.add_item("%s · %s · %s" % [row.label, access_label, "已回收" if row.recovered else ("门禁受限" if row.locked else "未搜索")])',
    2332: '  var route_note:="往返路线约 %.0f 米，不含排队；预计占本段 %d%%。%s" % [float(route.get("distance_m",0.0)),ceili(estimate*100.0),"剩余时间较少，建议改派就近居民。" if estimate>=0.75 else "仍有时间在本段结束前完成交接。"]',
    2335: '    "已回收" if row.recovered else (SIM.FIELD.receipt_text(str(route.reason))+"。" if submit.disabled else route_note),response]',
    2350: ' panel.set_meta("tutorial_id","物资账")',
    2354: '  if tutorial_mode and _tutorial_step_event()=="resources":guide.accept("resources"))',
    2380: ' pick.set_meta("tutorial_id","设施房间")',
    2390: '   status.text="房间：%s\\n权限：%s\\n门禁限制会阻断居民进出路径；室内已有居民仍可活动。" % [str(room.get("label",rid)),"限制中" if _pcg_habitat.is_room_locked(rid) else "开放"]',
    2397: '    var access_state:=_tr("tutorial.facilities.locked", "限制中") if _pcg_habitat.is_room_locked(selected_id) else _tr("tutorial.facilities.open", "开放")',
    2399: '    _notify(_tr("tutorial.facilities.reviewed", "已查看 %s：门禁%s。门禁影响通路，不代表在场者的意愿。") % [str(selected_room.get("label",selected_id)),access_state])',
    2406: '  var confirm_access:=_button(_tr("tutorial.facilities.confirm","已查看门禁，继续 →"),func():',
    2411: '  confirm_access.set_meta("tutorial_id","设施确认")',
    2420: '  _notify(_tr("tutorial.action_blocked", "此设施检查为只读；教学结束后可在正式剧本中修改门禁。"))',
    2548: '  _notify(_tr("tutorial.route.safe_required", "统一窗口会让部分居民无法领取。请选择错峰窗口，再开始教学段。"))',
    2554: ' _notify("领取窗口已改为："+SIM.ROUTE_LABELS[clampi(index,0,SIM.ROUTE_LABELS.size()-1)]+"。它会改变实际可达性与时间代价。")',
    2565: ' _notify("已修改提议。愿意尝试不等于保证到岗；请同时看通路、疲劳与边界。")',
    2585: '  event_tape.text="已切换到第%d层。上下层不直接连通，只能通过楼梯连接。" % next_floor',
    2632: '  _notify("本段正在执行，不能修改已下达的安排。")',
    2651: ' if sim.state.phase!="planning":_notify("先完成当前段的复核，再开始下一段。");return',
    2679: ' if not result.get("ok",false):_notify("结算失败："+str(result));return',
    2684: '   _notify(_tr("tutorial.rollback.failure", "教学保护：%s。已恢复本段开始前的安排，请调整后重试。") % failure)',
    2697: ' var outcome:=str(receipt.text) if not receipt.is_empty() else "检查本段结果、物资变化和不同来源的记录。"',
    2761: '   _notify(_tr("tutorial.rollback.failed", "保护点无法重建，教学状态未改动。"))',
    2803: ' _notify(_tr("tutorial.rollback.restored", "已回到教学保护点。"))',
    2826: '     "new_death":if new_death:return _tr("tutorial.rollback.death","出现了死亡结果")',
    2827: '     "new_unserved":if new_unserved:return _tr("tutorial.rollback.shortage","本段出现未满足供给")',
    2829: '     "new_coercion":if new_coercion:return _tr("tutorial.rollback.coercion","出现了强制处置")',
    2830: '     "new_privacy_breach":if new_privacy_breach:return _tr("tutorial.rollback.privacy","发生了未授权的信息扩散")',
    2832: '  if new_death:return _tr("tutorial.rollback.death","出现了死亡结果")',
    2833: '  if new_unserved:return _tr("tutorial.rollback.shortage","本段出现未满足供给")',
    2933: ' col.add_child(_wrap("每人一个主要安排。居民可能拒绝、后撤或转向互助；行程和对象排队共用本段时间。",14,C.text))',
    2941: '   if key=="route":option.set_meta("tutorial_id","调度里的领取窗口")',
    2956: '  task.set_meta("tutorial_id","调度安排")',
    3018: ' provenance_button.set_meta("tutorial_id","核对材料来源")',
    3074: '  _notify(_tr("tutorial.action_blocked", "先完成当前教学步骤，再进行其他安排。"))',
    3126: '  col.add_child(_wrap(_tr("tutorial.mandatory_hint", "教学必须完成。退出后重新选择教学，将从头开始。"),14,C.muted))',
    3148: '  _notify(_tr("tutorial.no_save", "教学档不写入正式存档；退出后重新选择教学将从头开始。"))',
    3150: ' if ecology.running:_notify("行动时段尚未结束，请先完成结算。");return',
    3160: '  _notify(_tr("tutorial.no_load", "教学档不读取正式存档；退出后重新选择教学将从头开始。"))',
    3162: ' if ecology.running:_notify("请先完成本段，再载入存档。");return',
}


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def is_unbalanced(line: str) -> bool:
    if not line.strip() or line.lstrip().startswith("#"):
        return False
    quote = False
    escaped = False
    for ch in line:
        if ch == '"' and not escaped:
            quote = not quote
        escaped = ch == "\\" and not escaped
        if ch != "\\":
            escaped = False
    return quote


def main() -> None:
    if not SOURCE.is_file() or not BASELINE_BUNDLE.is_file():
        raise SystemExit("repair source/bundle missing")
    current_bytes = SOURCE.read_bytes()
    if digest(current_bytes) != "798ea57b56531608b8b1293f8bdeeaacc1c2a43e97e37bb1e9d736f70057057c":
        raise SystemExit("game_shell.gd changed after the audited snapshot; refusing stale line repairs")
    current = current_bytes.decode("utf-8-sig").splitlines()
    with zipfile.ZipFile(BASELINE_BUNDLE) as archive:
        baseline_bytes = archive.read(BASELINE_ENTRY)
    baseline = baseline_bytes.decode("utf-8-sig").splitlines()

    matcher = difflib.SequenceMatcher(None, baseline, current, autojunk=False)
    opcodes = matcher.get_opcodes()
    restore_map: dict[int, int] = {}
    for tag, b0, b1, c0, c1 in opcodes:
        if tag == "equal":
            for offset in range(c1 - c0):
                restore_map[c0 + offset] = b0 + offset
        elif tag == "replace" and b1 - b0 == c1 - c0:
            for offset in range(c1 - c0):
                restore_map[c0 + offset] = b0 + offset

    repaired: list[int] = []
    unresolved: list[tuple[int, str]] = []
    for index, line in enumerate(current):
        manual_replacement = MANUAL_REPAIRS.get(index + 1)
        if manual_replacement is not None:
            current[index] = manual_replacement
            repaired.append(index + 1)
            continue
        if not is_unbalanced(line):
            continue
        baseline_index = restore_map.get(index)
        if baseline_index is None or is_unbalanced(baseline[baseline_index]):
            unresolved.append((index + 1, line))
            continue
        current[index] = baseline[baseline_index]
        repaired.append(index + 1)

    BACKUP.parent.mkdir(parents=True, exist_ok=True)
    if BACKUP.exists():
        raise SystemExit(f"backup exists; refusing overwrite: {BACKUP}")
    BACKUP.write_bytes(current_bytes)
    output = ("\n".join(current) + "\n").encode("utf-8-sig")
    SOURCE.write_bytes(output)
    print(f"backup={BACKUP}")
    print(f"baseline_sha256={digest(baseline_bytes)}")
    print(f"before_sha256={digest(current_bytes)}")
    print(f"after_sha256={digest(output)}")
    print(f"restored_lines={len(repaired)} lines={repaired}")
    print(f"unresolved_lines={len(unresolved)}")
    for line_number, line in unresolved:
        print(f"UNRESOLVED {line_number}: {line.encode('unicode_escape').decode('ascii')}")


if __name__ == "__main__":
    main()
