extends Mission
## File Recovery: gather every loose file. Stolen files can be won back from their carrier
## until it folds home; whatever is lost costs pay and grade.


func status() -> String:
	return "%d/%d" % [_resolved(), sim.files_total]


func _resolved() -> int:
	return sim.files_total - sim.files.size()


func steps() -> Array:
	var gone: int = sim.stats["lost"] + sim.stats["burned"]
	var text := "Recover the loose files (%d of %d)" % [sim.stats["files"], sim.files_total]
	if gone > 0:
		text += ", %d lost" % gone
	return [{"text": text, "done": sim.files.is_empty()}, gate_step(sim.gate_open)]


func target() -> Dictionary:
	if sim.gate_open:
		return gate_target()
	return _file_target()


func _file_target() -> Dictionary:
	var best := {}
	var low := INF
	for f in sim.files:
		var d := sim.dist(sim.player.pos, f.pos) + (500.0 if f.carrier else 0.0) + (250.0 if f.blotted else 0.0)
		if d < low:
			low = d
			best = {"pos": f.pos, "r": 40.0, "hold": false, "label": "Loose file", "ship": f.carrier, "blot": f if f.blotted else null}
	return best


func step(_dt: float) -> void:
	if sim.files.is_empty() and not sim.gate_open:
		sim.open_gate("All files accounted for. The fold gate is open.")


func farewell() -> String:
	return "Files recovered. The sector is stable."
