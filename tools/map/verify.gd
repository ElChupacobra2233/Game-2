extends SceneTree
## Headless import and dial-plan smoke checks. Run from the game directory.
func _init() -> void:
	var failed := false
	var entries = JSON.parse_string(FileAccess.get_file_as_string("res://art/transcripts.json"))
	if not entries is Dictionary:
		push_error("Missing plain-text copies")
		quit(1)
		return
	for item in ["map", "photo", "photo_late", "directory", "archive"]:
		if str(entries.get(item, "")).strip_edges().is_empty():
			push_error("Missing accessible text for " + item)
			failed = true
		var tex := load("res://art/" + item + ".png") as Texture2D
		var width := 1536 if item.begins_with("photo") else 3000
		if tex == null or tex.get_width() != width or tex.get_height() * 3 != width * 2:
			push_error("Bad texture or dimensions for " + item)
			failed = true
		elif not tex.get_image().has_mipmaps():
			push_error("Missing mipmaps for " + item)
			failed = true
	var shift := FileAccess.get_file_as_string("res://sim/shift.gd")
	for dial in ["2174", "3103", "6211", "0009", "154.3", "155.7", "162.4", "150.9"]:
		if not str(entries.get("directory", "")).contains(dial):
			push_error("Missing accessible directory number " + dial)
			failed = true
		if shift.find('"' + dial + '"') < 0:
			push_error("No matching contact in simulation for " + dial)
			failed = true
	for clue in ["Cider Bridge", "Quarry Bridge", "Ridge Cut", "Pine Rest", "double siren", "Crossing bell", "packing", "six minutes", "one lane"]:
		if not str(entries.get("map", "")).to_lower().contains(clue.to_lower()):
			push_error("Missing accessible map clue " + clue)
			failed = true
	if entries.get("photo") == entries.get("photo_late"):
		push_error("The two photographs need different descriptions")
		failed = true
	if not failed:
		print("Loaded five 3:2 paper assets with mipmaps, confirmed transcripts and found eight directory contacts.")
	quit(1 if failed else 0)
