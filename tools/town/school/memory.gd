extends "res://../tools/town/walk.gd"
## What lies in the video memory while the school stands: every texture that is loaded, biggest first.
##	tools/town/school/memory.sh

func _do(line: String) -> void:
	if line!="memory":
		await super(line)
		return
	RenderingServer.force_draw(false)
	var info := func(what: int) -> float: return RenderingServer.get_rendering_info(what)/1048576.
	print("MEMORY  all %.1f MB, textures %.1f, buffers %.1f" % [info.call(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),info.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),info.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)])
	var rows := []
	_search("res://",rows)
	rows.sort_custom(func(a,b): return a[0]>b[0])
	var sum := 0.
	for row in rows: sum += row[0]
	for row in rows: print("TEXTURE  %6.2f MB  %s" % row)
	print("MEMORY  %d loaded textures from files, %.1f MB" % [rows.size(),sum])

func _search(folder: String, rows: Array) -> void:
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with("."): _search(folder.path_join(name),rows)
	for name in DirAccess.get_files_at(folder):
		if not name.ends_with(".import"): continue
		var path := folder.path_join(name.trim_suffix(".import"))
		if not ResourceLoader.has_cached(path): continue
		var it: Resource = ResourceLoader.get_cached_ref(path)
		if it is PackedScene:
			continue
		if it is Texture2D or it is TextureLayered:
			var image: Image = it.get_image() if it is Texture2D else it.get_layer_data(0)
			if not image: continue
			var layers: int = 1 if it is Texture2D else it.get_layers()
			rows.append([image.get_data_size()*layers/1048576.,"%dx%d%s f%d%s %s" % [image.get_width(),image.get_height()," x%d" % layers if layers>1 else "",image.get_format()," mips" if image.has_mipmaps() else "",path]])
