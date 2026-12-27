extends Resource

@export var chill: Resource
@export var spread: Resource
@export var target_hp := 1000
@export var moving_speed := 24.0
@export var pit_contact_ticks := 150
@export var chill_application_ticks: Array[int] = [0, 60, 120, 180, 720]
