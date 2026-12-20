extends RefCounted
## County bollards and two dropped chains, all in the existing works draw.
## Keep water contact and the model on one survey, in metres.
const Batch = preload("res://storm/batch.gd")
const WEST := Vector4(-5.01,-3.96,-2.01,1.28)
const EAST := Vector4(2.35,3.69,6.,7.08)
const ROW := Vector2(-20.915,.135)
const STEEL := Color("7c7d72")
const TAR := Color("292821")
const TAPE := Color("d2a24f")
const STRIPE := Color("a67131")

static func mark(park: Batch, asphalt: float) -> void:
	var last := Vector3.ZERO
	for i in range(8):
		var x := WEST[i] if i<4 else EAST[i-4]
		var p := Vector3(x,asphalt,ROW.x+x*ROW.y)
		var cap := p+Vector3.UP*(1.073+.018*cos(x*4.))
		park.rod(p,cap,.077,TAR,10)
		park.rod(cap,cap+Vector3.UP*.017,.081,STEEL,10,.057)
		park.rod(cap-Vector3.UP*.036,cap,.081,STRIPE,10)
		for y in [.036,.447]:
			park.rod(cap-Vector3.UP*y,cap-Vector3.UP*(y+.222),.079,TAPE,10)
			park.rod(cap-Vector3.UP*(y+.18),cap-Vector3.UP*(y+.207),.081,STRIPE,10)
		var pin := cap-Vector3.UP*.314
		park.rod(pin-Vector3.RIGHT*.102,pin+Vector3.RIGHT*.102,.023,STEEL,6)
		if i==1 or i==7:
			_slack(park,last+Vector3.RIGHT*.092,pin-Vector3.RIGHT*.092)
		last = pin

static func _slack(park: Batch, a: Vector3, b: Vector3) -> void:
	var last := a
	for k in range(1,19):
		var f := k/18.
		var end := a.lerp(b,f)-Vector3.UP*(1.32*f*(1.-f))
		var axis := end-last
		if k%2:
			var side := Vector3(-axis.y,axis.x,.0).normalized()*.013
			for s: float in [-1.,1.]:
				park.bar(last+side*s,end+side*s,.012,STEEL)
			park.bar(end-side,end+side,.012,STEEL)
		else:
			park.bar(last-axis*.13,end+axis*.13,.012,TAR,.038)
		last = end

static func contact(flood: ShaderMaterial) -> void:
	flood.set_shader_parameter("west_posts",WEST)
	flood.set_shader_parameter("east_posts",EAST)
	flood.set_shader_parameter("post_line",ROW)
