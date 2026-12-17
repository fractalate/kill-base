extends RefCounted

const BUILD := "P01.4"
const SEED := 1042
const TILE := 16
const GRID := Vector2i(80, 45)
const BOUNDS := Rect2i(Vector2i.ZERO, GRID * TILE)
const CENTER := Vector2i(640, 360)
const LANES := {
	"north": Vector2i(CENTER.x, 0), "south": Vector2i(CENTER.x, BOUNDS.end.y - 1),
	"west": Vector2i(0, CENTER.y), "east": Vector2i(BOUNDS.end.x - 1, CENTER.y),
}
const CORE := Rect2i(CENTER - Vector2i(32, 20), Vector2i(64, 40))
const WALLS := [
	Rect2i(616, 258, 48, 12), Rect2i(616, 450, 48, 12),
	Rect2i(490, 336, 12, 48), Rect2i(778, 336, 12, 48),
]
const TURRETS := [Rect2i(532, 284, 24, 24), Rect2i(724, 412, 24, 24)]
const NAO := Rect2i(564, 396, 24, 24)
const MOVE_SPEED := 192.0
const ROOF_SIZE := Vector2i(168, 144)


static func roof_positions() -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	for x in [112, 296, 816, 1000]:
		for y in [64, 504]:
			positions.append(Vector2i(x, y))
	return positions
