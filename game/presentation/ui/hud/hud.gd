extends CanvasLayer

const Rules := preload("res://gameplay/combat/rules.gd")
const ContentSource := preload("res://core/content_registry/content.gd")
var Content: ContentSource = ContentSource.prototype()


func _ready() -> void:
	for panel in get_children():
		panel.set_meta("home", panel.get_rect())


func _repair_hint(run: Node) -> String:
	var binding: String = "RB / R1" if run.controls.using_pad else "E"
	var hp: int = run.get_node("World").hp[run.repair_target]
	var action: String = "Repair" if run.get_node("World").standing(run.repair_target) else "Rebuild"
	var status := "Hold %s" % binding
	if run.team.bp < Rules.REPAIR.cost:
		status += "   •   Need %d BP" % Rules.REPAIR.cost
	elif run.site_blocked:
		status = "Clear the site"
	elif not run.controls.movement().is_zero_approx():
		status += "   •   Stand still"
	elif run.controls.repair_held:
		status = "%s   •   %d BP per step" % [binding, Rules.REPAIR.cost]
	return "%s   %d/%d HP    %s" % [action, hp, run.get_node("World").buildings.maximum_at(run.repair_target), status]


func refresh(run: Node) -> void:
	Content = run.Content
	var mode: Node = run.extension
	var entry: bool = mode != null and mode.entry_index >= 0
	$Rewards.visible = not mode or mode.combat_enabled() or mode.maintenance()
	var primary: Dictionary = run.context.read_model(&"legacy").participants[0]
	$Rewards/XP.text = "XP  %d" % primary.xp
	$Rewards/BP.text = "Team BP  %d" % run.team.bp
	$MapBackground/MapName.text = mode.status() if mode else "%s    %d / %d HP" % [
		primary.name.to_upper(), primary.health.hp, primary.health.max_hp]
	var pad: bool = run.controls.using_pad
	var prompt := _repair_hint(run) if run.repair_target.has_area() else ""
	var building_id: String = run.building_work.nearest(run.participants[0])
	if not building_id.is_empty():
		var record: Dictionary = run.get_node("World").buildings.snapshot(building_id)
		var step: Dictionary = run.get_node("World").buildings.next_upgrade(building_id)
		var binding := "LB" if pad else "F"
		if not record.pending.is_empty():
			prompt += "   Hold %s • Choose path (paid)" % binding
		elif not step.is_empty() and record.lifecycle == "operational":
			prompt += "   Hold %s • Upgrade %d BP • %.1fs • %d%%" % [binding, step.cost, step.hold_ticks / 60.0, 100 * run.participants[0].upgrade_ticks / step.hold_ticks]
	if run.controls.disconnected:
		prompt = "Reconnect pad + press A to rejoin   /   WASD to play"
	elif not run.core_alive():
		prompt = "Core down    •    Maintenance offline"
	elif mode:
		prompt = mode.prompt_for(pad, prompt)
	elif prompt.is_empty() and run.participants.size() > 1:
		prompt = "P1 WASD / Mouse / E repair / F upgrade    P2 Pad 0    Esc / Start Menu"
	elif prompt.is_empty():
		prompt = "Left stick   Move     Right stick   Aim     Start   Menu" if pad else "WASD   Move     Mouse   Aim     Esc   Menu"
	$PromptBackground/Prompt.text = prompt
	var seconds: int = run.ticks / preload("res://core/session/run_clock.gd").RATE
	$ClockBackground/Clock.text = "%02d:%02d" % [seconds / 60, seconds % 60]
	for panel in get_children():
		var home: Rect2 = panel.get_meta("home")
		var shift := 0
		if entry and panel == $ClockBackground:
			shift = 80
		elif entry and panel == $PromptBackground:
			shift = -76
		elif run.actors().any(func(actor): return home.grow(32).has_point(actor.position)):
			shift = -600 if home.position.y > 360 else 600
		panel.position.y = home.position.y + shift
