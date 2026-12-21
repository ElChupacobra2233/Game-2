extends SceneTree
## Compare complete imported images, including mipmaps, across checkouts.
## Import both checkouts first. From the new game/ run
## godot --headless -s ../tools/qa/loading_assets.gd -- --reference=/absolute/path/to/earlier/game
## Reverse read order on the second pass. Measure file read and decode
## together, apart from the subsequent pixel comparison. This does not
## include artwork upload costs on a hardware graphics driver.
const FILES := [
	"duty/grain.png","duty/planes.png","art/desk_survey.png",
	"art/map.png","art/directory.png","art/crossings.png"
]
var failures := 0
var reference := ""

func _init()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--reference="): reference=arg.trim_prefix("--reference=")
	call_deferred("run")

func fail(message:String) -> void:
	push_error(message)
	failures+=1

func mapped(directory:String,key:String)->String:
	var import_file:=ConfigFile.new()
	var sidecar:=directory.path_join(key+".import")
	if import_file.load(sidecar)!=OK:
		fail("Missing sidecar "+sidecar)
		return ""
	if directory=="res://" and import_file.get_value("params","compress/mode",-1)!=3:
		fail("Expected an uncompressed import for "+sidecar)
		return ""
	var relative:String=import_file.get_value("remap","path","")
	if not relative.ends_with(".ctex"):
		fail("Expected a GL Compatibility .ctex file from "+sidecar)
		return ""
	return directory.path_join(relative.trim_prefix("res://"))

func main_cpu_ms()->float:
	if OS.get_name()=="Linux":
		var f:=FileAccess.open("/proc/self/schedstat",FileAccess.READ)
		if f: return float(f.get_line().split(" ")[0])*.000001
	return -1.

func compare(key:String,pass_no:int)->void:
	var ref:=mapped(reference,key)
	var path:=mapped("res://",key)
	if ref=="" or path=="": return
	var previous:Image
	var order: Array[String]=[path,ref]
	if pass_no%2: order.reverse()
	for file in order:
		var begin:=Time.get_ticks_usec()
		var cpu:=main_cpu_ms()
		var tex:=CompressedTexture2D.new()
		var result:=tex.load(file)
		var elapsed:=.001*(Time.get_ticks_usec()-begin)
		var ms:=main_cpu_ms()-cpu if cpu>=0. else -1.
		if result!=OK:
			fail("Cannot load "+file)
			continue
		var image:=tex.get_image()
		if not image:
			fail("Cannot recover texture "+file)
			continue
		var size:=FileAccess.open(file,FileAccess.READ).get_length()
		if file==path and size<image.get_data_size():
			fail("Compressed cache still present for "+key+". Reimport this checkout.")
		print("IMAGE ",JSON.stringify({"sample":pass_no,"key":key,"reference":file==ref,
			"format":image.get_format(),"mipmaps":image.get_mipmap_count(),"size":str(image.get_size()),
			"elapsed_ms":elapsed,"main_cpu_ms":ms,"storage":size,"memory":image.get_data_size()}))
		if previous:
			if (previous.get_format()!=image.get_format() or previous.get_size()!=image.get_size()
					or previous.get_mipmap_count()!=image.get_mipmap_count() or previous.get_data()!=image.get_data()):
				fail("Imported pixels or mipmaps changed for "+key)
		else:
			previous=image

func run()->void:
	if not reference.is_absolute_path() or reference.trim_suffix("/")==ProjectSettings.globalize_path("res://").trim_suffix("/"):
		fail("Supply -- --reference=/path/to/earlier/game")
	else:
		for pass_no in 2:
			for key in FILES:
				compare(key,pass_no)
	print("Imported texture differences or errors ",failures)
	quit(int(failures>0))
