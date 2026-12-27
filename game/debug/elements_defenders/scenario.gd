extends RefCounted

const TITLE := "Fire and ice / Defender spread ON"
const ACTION := "Next case (fire pit / Chill / contact spread)"
const Demo := preload("res://debug/elements/scenario.gd")

static func configuration() -> RefCounted:
	return Demo.configuration(true)

static func configure(run: Node) -> void:
	Demo.configure(run)

static func available(run: Node) -> bool:
	return Demo.available(run)

static func perform(run: Node) -> void:
	Demo.perform(run)
