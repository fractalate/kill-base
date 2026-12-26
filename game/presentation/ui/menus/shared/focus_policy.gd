extends Resource

# Stable semantic order, independent of scene nesting and visual order.
@export var order: Array[StringName] = []
@export var initial: StringName
@export var initial_by_state: Dictionary = {}


func apply(buttons: Array, preferred: StringName = &"", state: StringName = &"") -> void:
	var eligible := buttons.filter(func(button): return button.is_visible_in_tree() and not button.disabled)
	eligible.sort_custom(func(a, b):
		var first := _rank(a.action)
		var second := _rank(b.action)
		return first < second if first != second else buttons.find(a) < buttons.find(b))
	for i in eligible.size():
		var button: Control = eligible[i]
		var previous: NodePath = button.get_path_to(eligible[posmod(i - 1, eligible.size())])
		var following: NodePath = button.get_path_to(eligible[(i + 1) % eligible.size()])
		button.focus_neighbor_top = previous
		button.focus_neighbor_left = previous
		button.focus_previous = previous
		button.focus_neighbor_bottom = following
		button.focus_neighbor_right = following
		button.focus_next = following
	if eligible.is_empty():
		return
	var target := preferred if preferred != &"" else StringName(initial_by_state.get(state, initial))
	for button in eligible:
		if button.action == target:
			button.grab_focus()
			return
	eligible[0].grab_focus()


func _rank(action: StringName) -> int:
	var index := order.find(action)
	return index if index >= 0 else order.size()
