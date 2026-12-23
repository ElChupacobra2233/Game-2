extends SceneTree
## Plays the frame times of several computers to the automatic 3D resolution.
const Resolution := preload("res://world/resolution.gd")
var total := 0
var failed := 0

func _init() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		failed += 1
		push_error(label)

## `pixels` and `rest` are what the card needs for the full window and for all
## that does not depend on its size, `code` what the processor needs, in ms.
func play(way: Node, minutes: float, wanted: float, pixels: float, rest: float, code: float, lowest: float, sync: bool, says: bool) -> Dictionary:
	var changes := 0
	var slow := 0
	var looks := int(minutes*60./Resolution.LOOK)
	var rate := 0.
	for i in looks:
		var card: float = pixels*way.scale*way.scale+rest
		var frame := maxf(card,code)
		var tick := 1000./wanted
		# A display that waits for the beam shows every, every second or every third one.
		if sync: frame = ceilf(frame/tick-.001)*tick
		rate = minf(wanted,1000./frame)
		if rate<wanted*Resolution.LATE: slow += 1
		if way.look(rate,wanted,card if says else 0.,lowest): changes += 1
		check(way.scale>=lowest-.001 and way.scale<=1.001,"Scale %.2f left its range"%way.scale)
	return {"changes":changes,"slow":slow,"looks":looks,"rate":rate,"scale":way.scale}

func run() -> void:
	for says: bool in [true,false]:
		for sync: bool in [true,false]:
			var how := " (timer %s, sync %s)"%[says,sync]
			var way := Resolution.new()
			var got := play(way,20.,60.,6.,2.,5.,.6,sync,says)
			check(got.changes==0 and got.scale==1.,"A quick card keeps every pixel"+how)
			# A small card behind a large display.
			got = play(way,3.,60.,38.,3.,5.,.3,sync,says)
			check(got.rate>=59. and got.scale<=.605 and got.scale>=.4,"A slow card gets fewer pixels: %.2f at %.0f"%[got.scale,got.rate]+how)
			check(got.slow<=14,"It takes %.0f s to get there"%(got.slow*Resolution.LOOK)+how)
			got = play(way,30.,60.,38.,3.,5.,.3,sync,says)
			check(got.slow<=got.looks*.03,"And it settles: %d of %d looks late"%[got.slow,got.looks]+how)
			# The same card in a small window.
			got = play(way,20.,60.,9.,2.,5.,.6,sync,says)
			check(got.scale==1.,"Room to spare brings the pixels back: %.2f"%got.scale+how)
			way.free()
			way = Resolution.new()
			got = play(way,1.,60.,5.,2.,26.,.6,sync,says)
			check(got.scale==1.,"A slow processor does not cost any pixels: %.2f"%got.scale+how)
			got = play(way,60.,60.,5.,2.,26.,.6,sync,says)
			check(got.changes<=20,"Nor does it try again all the time: %d"%got.changes+how)
			way.free()
			way = Resolution.new()
			# Not even the fewest pixels are enough, but they are better than all.
			got = play(way,5.,60.,90.,8.,5.,.6,sync,says)
			check(got.scale<=.601,"A hopeless card keeps the fewest pixels: %.2f"%got.scale+how)
			way.free()
			way = Resolution.new()
			got = play(way,5.,30.,38.,3.,5.,.6,sync,says)
			check(got.rate>=29.,"The player's own limit counts: %.0f"%got.rate+how)
			way.free()
	check(is_equal_approx(Resolution.least(720),.6) and is_equal_approx(Resolution.least(1080),.6),"Small windows")
	check(is_equal_approx(Resolution.least(1440),.45) and is_equal_approx(Resolution.least(2160),.3),"Large displays")
	# A county camera on the whole screen has 480 lines, whatever the window has.
	var way := Resolution.new()
	root.add_child(way)
	way.scale = .85
	for lines in [720,800,1080,400]:
		root.size = Vector2i(1280,lines)
		way.limit(480.)
		check(is_equal_approx(way.cap,minf(480./lines,1.)) and way.scale==.85,"A return of %d lines: %.2f"%[lines,way.cap])
	way.limit(0.)
	check(way.cap==1. and way.scale==.85,"The world gets its lines back")
	way.free()
	print("Resolution: %d checks, %d failed"%[total,failed])
	quit(1 if failed else 0)
