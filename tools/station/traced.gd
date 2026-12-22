extends RefCounted
## What the checks share about the traced light of the dispatch room.

## Whether a finish takes its light from the traced maps, either directly or
## through a file that it includes.
static func takes(material: Material) -> bool:
	return material is ShaderMaterial and material.shader!=null and _reads(material.shader.code,{})

static func _reads(code: String, seen: Dictionary) -> bool:
	if code.contains("world/room_light.gdshaderinc"): return true
	for line in code.split("\n"):
		if not line.begins_with("#include"): continue
		var path := line.get_slice("\"",1)
		if seen.has(path): continue
		seen[path] = true
		if _reads(load(path).code,seen): return true
	return false
