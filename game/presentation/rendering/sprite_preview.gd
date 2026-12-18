extends Node2D

const Catalog := preload("res://presentation/rendering/sprite_catalog.gd")
const MINT := Color("63e1bd")
const GOLD := Color("ffc56f")
const MUTED := Color("a1b6ce")
const GRID := Color("31435a")
const NAO := "defenders/nao"
const VERTICAL := "buildings/barricade_vertical"
# These sample footprints describe the drawing list, never gameplay collision.
const SLOTS := {
	"buildings/street_building": Vector2(168, 144),
	"buildings/barricade": Vector2(48, 12),
	VERTICAL: Vector2(12, 48),
	"buildings/rubble": Vector2.ZERO,
	"buildings/core": Vector2(64, 40),
	"buildings/turret": Vector2(24, 24),
	NAO: Vector2(24, 24),
	"weapons/naginata": Vector2.ZERO,
	"enemies/boss": Vector2(64, 64),
	"enemies/elite": Vector2(32, 32),
	"enemies/android": Vector2(20, 20),
	"enemies/shooter": Vector2(20, 20),
	"enemies/runner": Vector2(16, 16),
	"weapons/shuriken": Vector2.ZERO,
	"pickups/xp": Vector2.ZERO,
	"pickups/bp": Vector2.ZERO,
}

var catalog := Catalog.new()
var guides := true
var mirrored := false
var wrong_size := false


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.keycode:
		KEY_G:
			guides = not guides
		KEY_M:
			mirrored = not mirrored
		KEY_B:
			wrong_size = not wrong_size
			var frame: Catalog.Frame = Catalog.declarations()[VERTICAL]
			if wrong_size:
				frame.path = catalog.frames["buildings/barricade"].path
			catalog.register(VERTICAL, frame)
		_:
			return
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("101928"))
	_text("GIANT CROSSWALK", Vector2(28, 30), 14, MINT)
	_text("Sprite atlas", Vector2(26, 67), 30)
	var count := catalog.status.values().count("Painted")
	_text("%d / 16 painted" % count, Vector2(238, 63), 17, MINT if count == 16 else GOLD)
	_text("Frame  /  footprint in pixels", Vector2(526, 60), 16, MUTED)
	_text("16 px grid", Vector2(826, 60), 16, MUTED)
	draw_rect(Rect2(950, 46, 15, 15), MINT, false, 1)
	_text("Footprint", Vector2(975, 60), 16, MUTED)
	_anchor(Vector2(1112, 54))
	_text("Anchor", Vector2(1128, 60), 16, MUTED)
	var index := 0
	for key: String in SLOTS:
		var column := floori(index / 4.0)
		var row := index % 4
		var origin := Vector2(28 + 309 * column, 88 + 144 * row)
		var size := Vector2(297, 134)
		if column == 0:
			if row == 0:
				size.y = 276
			else:
				origin.y = 374 + (row - 1) * 96
				size.y = 86
		_slot(key, Rect2(origin, size), index == 0)
		index += 1
	_hotkey(28, "G", "Guides", guides)
	_hotkey(226, "M", "Mirror Nao", mirrored)
	_hotkey(458, "B", "Wrong barricade", wrong_size)
	_text("1:1    /    1280 × 720", Vector2(1104, 696), 16, MUTED)


func _slot(key: String, card: Rect2, large: bool) -> void:
	draw_rect(card, Color("1c2a41"))
	var stage := Rect2(card.position, Vector2(108, card.size.y))
	if large:
		stage.size = Vector2(card.size.x, 224)
	draw_rect(stage, Color("24344b"))
	var size := Vector2(catalog.frames[key].size)
	var feet := (stage.get_center() + Vector2(0, size.y * 0.5)).round()
	var footprint: Vector2 = SLOTS[key]
	if guides:
		for x in range(int(stage.get_center().x), int(stage.end.x), 16):
			var opposite := 2 * stage.get_center().x - x
			for line_x in [x, opposite]:
				draw_rect(Rect2(line_x, stage.position.y, 1, stage.size.y), GRID)
		for y in range(int(stage.position.y + fposmod(feet.y - stage.position.y, 16)), int(stage.end.y), 16):
			draw_rect(Rect2(stage.position.x, y, stage.size.x, 1), GRID)
	catalog.draw_frame(self, key, feet, mirrored and key == NAO)
	if guides:
		if footprint != Vector2.ZERO:
			var top_left := feet - Vector2(footprint.x * 0.5, footprint.y)
			draw_rect(Rect2(top_left, footprint), MINT, false, 1)
		# A dot centered on an 8 px icon would cover much of the artwork.
		if size.y <= 20:
			draw_colored_polygon(PackedVector2Array([
				feet, feet + Vector2(-4, 6), feet + Vector2(4, 6)]), GOLD)
		else:
			_anchor(feet)
	var state := catalog.status[key]
	var name_at := stage.position + Vector2(122, floorf(stage.size.y / 2) - 15)
	if large:
		name_at = card.position + Vector2(14, 245)
	var title := key.get_file().capitalize()
	if key.begins_with("pickups/"):
		title = title.to_upper()
	_text(title, name_at, 17)
	var geometry := _dimensions(size) + "   /   " + _dimensions(footprint)
	_text(geometry, name_at + Vector2(0, 21), 14, MUTED)
	var status_at := name_at + (Vector2(193, 0) if large else Vector2(0, 42))
	_text(state, status_at, 14, MINT if state == "Painted" else GOLD)


func _dimensions(size: Vector2) -> String:
	return "%d × %d" % [size.x, size.y] if size != Vector2.ZERO else "—"


func _anchor(at: Vector2) -> void:
	draw_circle(at, 5, Color("101928"))
	draw_circle(at, 3, GOLD)


func _hotkey(x: int, key: String, label: String, enabled: bool) -> void:
	var tint := MINT if enabled else MUTED
	draw_rect(Rect2(x, 674, 28, 28), tint, false, 1)
	_text(key, Vector2(x + 8, 694), 16, tint)
	_text(label + ("  On" if enabled else "  Off"), Vector2(x + 40, 694), 16, tint)


func _text(value: String, at: Vector2, size: int, tint := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)
