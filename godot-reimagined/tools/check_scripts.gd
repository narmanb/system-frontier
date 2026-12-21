extends Node
## Loads every script so parse and type errors surface in one place.
##   godot --headless --path . res://tools/check_scripts.tscn

func _ready() -> void:
	var bad := 0
	var n := 0
	for dir in ["res://src", "res://tools", "res://tests"]:
		for f in _walk(dir):
			n += 1
			var s: Resource = ResourceLoader.load(f, "", ResourceLoader.CACHE_MODE_REUSE)
			if s == null or not (s as GDScript).can_instantiate():
				print("BAD ", f)
				bad += 1
	print("checked %d scripts, %d bad" % [n, bad])
	get_tree().quit(1 if bad > 0 else 0)


func _walk(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for sub in d.get_directories():
		out.append_array(_walk(dir + "/" + sub))
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	return out
