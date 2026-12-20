extends SceneTree
func _init() -> void:
	var out = FileAccess.open("res://../build/ENGINE.txt",FileAccess.WRITE)
	out.store_line("High Water Hotline uses Godot Engine " + Engine.get_version_info().string + "\n")
	out.store_line(Engine.get_license_text())
	out.store_line("\nComponents and third-party works included in Godot\n")
	for component in Engine.get_copyright_info():
		out.store_line(component.name)
		for part in component.parts:
			out.store_line("  "+part.license)
			for author in part.copyright:
				out.store_line("  "+author)
		out.store_line("")
	var licenses = Engine.get_license_info()
	for name in licenses:
		out.store_line(name)
		out.store_line(licenses[name])
	out.close()
	quit()
