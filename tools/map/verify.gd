extends SceneTree
## Headless import and dial-plan smoke checks. Run from the game directory.
func _init() -> void:
	var failed := false
	for item in ["map", "photo", "photo_late", "directory", "archive"]:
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
		if shift.find('"' + dial + '"') < 0:
			push_error("No matching contact in simulation for " + dial)
			failed = true
	if not failed:
		print("Loaded five 3:2 paper assets with mipmaps and found eight directory contacts.")
	quit(1 if failed else 0)
