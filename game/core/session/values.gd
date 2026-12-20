extends RefCounted

# Wire/read-model values cannot retain Nodes, Resources, Callables or live state.
static func valid(value: Variant) -> bool:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2I, TYPE_RECT2I:
			return true
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_VECTOR2:
			return value.is_finite()
		TYPE_RECT2:
			return value.position.is_finite() and value.size.is_finite()
		TYPE_ARRAY:
			for item in value:
				if not valid(item):
					return false
			return true
		TYPE_DICTIONARY:
			for key in value:
				if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or not valid(value[key]):
					return false
			return true
	return false
