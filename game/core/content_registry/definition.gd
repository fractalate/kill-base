extends Resource

# References between packs use IDs. Art paths are relative to this resource.
@export var id: String
@export_enum("setting", "map", "roster", "defender", "weapon", "gear", "enemy_pack", "enemy", "building", "art", "rewards") var kind: String
@export var data: Dictionary
@export var frames: Dictionary
