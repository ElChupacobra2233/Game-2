extends RefCounted
## One of tonight's names the way the dispatcher writes it: the time, who it was,
## a tick for the living. The desk, the log and the closing sheet all take their
## rows from here, so a line is as long and as crooked in one as in the others.
## Lengths are in sizes of the writing, places are on its baseline.
const HAND := preload("res://desk/DeskPencil.ttf")
const GAP := .62	# Between the time and the name.
const TICK := .86	# What a tick takes up after the name.
const LEAD := Color(.31,.33,.36)
const CREST := .275	# The middle of a small letter.
const PAST := .24	# The line starts before the name and ends behind it.
const BROAD := .088	# Half as wide as the wax.
const STEP := .11

static func clock(at:float) -> String:
	var minute := posmod(int(at)/60-13,1440)
	return "%02d:%02d"%[minute/60,minute%60]

## The second at the front of a row in the log.
static func read(row:String) -> float:
	var hand := row.left(8).split_floats(":")
	return fposmod(hand[0]*3600.+hand[1]*60.+hand[2]-85620.,86400.) if hand.size()==3 else 0.

## Where the name begins, where it ends, and the end of the row.
static func places(row:Dictionary,size:int,font:Font=HAND) -> Vector3:
	var name := font.get_string_size(clock(row.at),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+GAP*size
	var end := name+font.get_string_size(row.who,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	return Vector3(name,end,end+size*(TICK if row.fate!="lost" else PAST))

## The size at which a row stays on its page.
static func fit(row:Dictionary,size:int,room:float,font:Font=HAND) -> int:
	return mini(size,floori(size*room/places(row,size,font).z))

static func write(on:CanvasItem,row:Dictionary,size:int,ink:=LEAD,font:Font=HAND) -> void:
	var at := places(row,size,font)
	on.draw_string(font,Vector2.ZERO,clock(row.at),HORIZONTAL_ALIGNMENT_LEFT,-1,size,ink)
	on.draw_string(font,Vector2(at.x,0.),row.who,HORIZONTAL_ALIGNMENT_LEFT,-1,size,ink)
	if row.fate=="missing":
		on.draw_string(font,Vector2(at.y+.30*size,0.),"?",HORIZONTAL_ALIGNMENT_LEFT,-1,size,ink)
	elif row.fate=="saved":
		var dice := _dice(row)
		var foot := Vector2(at.y+size*(.42+dice.randf_range(-.03,.03)),size*.015)
		# Pressed on the way down, let go on the way up.
		var down := foot-size*Vector2(.125+dice.randf_range(0.,.03),.215+dice.randf_range(-.03,.03))
		var up := foot+size*Vector2(.355+dice.randf_range(-.04,.05),-.67+dice.randf_range(-.06,.05))
		var bend := foot.lerp(up,.5)+size*Vector2(.030,.034)
		var points := PackedVector2Array([down,down.lerp(foot,.6)+size*Vector2(-.012,.012),foot])
		for i in range(1,8):
			var t := i/7.
			points.append(foot.lerp(bend,t).lerp(bend.lerp(up,t),t))
		var press := PackedColorArray()
		for i in points.size(): press.append(Color(ink,ink.a*(1. if i<3 else lerpf(.95,.55,(i-3)/6.))))
		on.draw_polyline_colors(points,press,maxf(1.2,size*.052),true)

static func _dice(row:Dictionary) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(str(row.id)+str(row.who))
	return dice

## The wax up to a share of its way. Always the same crooked line for the same
## name. It thins where the pencil left the paper and stops blunt where it was
## only held still.
static func cross(on:CanvasItem,row:Dictionary,size:int,share:float,font:Font=HAND) -> void:
	if share<=0.: return
	var at := places(row,size,font)
	var length := (at.y-at.x)/size+2.*PAST
	var drawn := length*minf(share,1.)
	var dice := _dice(row)
	var lean := dice.randf_range(-.004,.022)
	var bow := dice.randf_range(-.07,.09)
	var turn := Vector4(dice.randf(),dice.randf(),dice.randf(),dice.randf())*TAU
	var seed := dice.randf()
	var points := PackedVector2Array()
	var across := PackedVector2Array()
	var force := PackedColorArray()
	var rows := PackedInt32Array()
	var count := maxi(2,ceili(drawn/STEP)+1)
	for i in count:
		var s := drawn*i/(count-1.)
		var bend := _height(s,length,lean,bow,turn)
		var width := BROAD*(1.+.15*sin(1.3*s+turn.z)+.09*sin(5.3*s+turn.w))
		var press := .74+.13*sin(.83*s+turn.w)+.08*sin(3.1*s+turn.x)
		press = lerpf(press,1.,exp(-s*4.))
		var left := drawn-s
		if share>=1.:
			var lift := smoothstep(0.,.55,left)
			width *= .45+.55*lift
			press *= .42+.58*lift
		else:
			press = lerpf(press,1.,exp(-left*7.))
		var centre := Vector2(at.x+(s-PAST)*size,bend*size)
		var side := Vector2(0.,width*size*1.5)
		var hand := Color(seed,minf(1.,minf(s,left)),width/.2,press)
		points.append(centre-side)
		points.append(centre+side)
		across.append(Vector2(s,-1.5))
		across.append(Vector2(s,1.5))
		force.append(hand)
		force.append(hand)
		if i>0: rows.append_array([2*i-2,2*i-1,2*i,2*i-1,2*i+1,2*i])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(),rows,points,force,across)

## On a plain page the line is as long, and straight.
static func straight(on:CanvasItem,row:Dictionary,size:int,share:float,ink:Color,font:Font) -> void:
	if share<=0.: return
	var at := places(row,size,font)
	var from := Vector2(at.x-PAST*size,-.25*size)
	on.draw_line(from,from+Vector2((at.y-at.x+2.*PAST*size)*minf(share,1.),0.),ink,maxf(3.,size*.12))

static func _height(s:float,length:float,lean:float,bow:float,turn:Vector4) -> float:
	return -CREST-lean*(s-length*.5)-bow*sin(PI*s/length)+.026*sin(2.3*s+turn.x)+.012*sin(6.1*s+turn.y)
