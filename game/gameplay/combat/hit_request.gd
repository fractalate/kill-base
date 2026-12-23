extends RefCounted

# A service-issued hit formed against a living target, settled at most once.
const Attack := preload("res://gameplay/combat/attack_context.gd")
const Ids := preload("res://core/session/ids.gd")
var _service: WeakRef
var _attack: Attack
var _target: Ids.EntityId
var _calculation: Dictionary
var _settled := false
