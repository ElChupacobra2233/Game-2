extends SceneTree
## What a sheet loses when it is kept as BC7 in video memory. Reads a piece of 768 pixels
## from the middle of each and writes one line per sheet: rms and the 99.9th percentile of
## the error per channel, in steps of 255.
## godot --headless --path game -s ../tools/textures/measure.gd -- OUT NAME [NAME ...]
## Names are relative to game/. OUT is an absolute path; compress.py reads tools/textures/loss.txt.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := FileAccess.open(args[0],FileAccess.WRITE)
	for name in args.slice(1):
		var raw := Image.load_from_file(ProjectSettings.globalize_path("res://"+name))
		if raw==null:
			out.store_line("%s missing"%name)
			continue
		raw.convert(Image.FORMAT_RGBA8)
		var w := mini(768,raw.get_width()/4*4)
		var h := mini(768,raw.get_height()/4*4)
		var piece := raw.get_region(Rect2i((raw.get_width()-w)/8*4,(raw.get_height()-h)/8*4,w,h))
		var before := piece.get_data()
		if piece.compress(Image.COMPRESS_BPTC,Image.COMPRESS_SOURCE_GENERIC)!=OK or piece.get_format()!=Image.FORMAT_BPTC_RGBA:
			out.store_line("%s failed"%name)
			continue
		piece.decompress()
		piece.convert(Image.FORMAT_RGBA8)
		var after := piece.get_data()
		var line := ""
		for c in 4:
			var sum := 0.
			var count := 0
			var steps := PackedInt32Array()
			steps.resize(256)
			for i in range(c,before.size(),12):
				var d := absi(before[i]-after[i])
				sum += d*d
				steps[d] += 1
				count += 1
			var tail := 0
			var worst := 255
			while worst>0 and tail+steps[worst]<count/1000:
				tail += steps[worst]
				worst -= 1
			line += "  %s rms %.2f p99.9 %d"%["RGBA"[c],sqrt(sum/count),worst]
		out.store_line("%-44s%s"%[name,line])
		out.flush()
	quit()
