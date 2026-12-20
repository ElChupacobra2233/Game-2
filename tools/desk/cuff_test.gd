extends SceneTree
## Measure the throat of the cuff while the arm changes direction. The shirt
## has a nominal 60 by 46 mm inner collar, one thickness beyond the stitch line.
const Seat:=preload("res://duty/view.gd")
var vertices:=PackedVector3Array()
var checks:=0
var failures:=0
var vulnerable:=0
var worst:=.0
var trials:=0
var limit:=.0

func _init()->void: run.call_deferred()

func verify(ok:bool,description:String)->void:
	checks+=1
	if not ok:
		if failures<5: push_error(description)
		failures+=1

func sample(hand, tag:String)->void:
	var b:Basis=hand._materials.Palm.get_shader_parameter("hem")
	verify(b.is_equal_approx(hand._sleeve.basis) and b.is_finite(),"Sleeve transform "+tag)
	verify(b.is_equal_approx(hand._materials.Nail.get_shader_parameter("hem")),"Shared wrist space "+tag)
	var pivot:Vector3=hand._materials.Palm.get_shader_parameter("joint")
	verify(pivot.is_equal_approx(hand._sleeve.position),"Shared attachment "+tag)
	if vertices.is_empty():
		var mesh:Mesh=hand._hand.mesh
		for part in mesh.get_surface_count():
			var v:PackedVector3Array=mesh.surface_get_arrays(part)[Mesh.ARRAY_VERTEX]
			# Sample every seventh vertex behind the palm crease.
			for i in range(0,v.size(),7):
				if v[i].z>.033: vertices.append(v[i])
	var inverse:=b.transposed()
	var high:=.0
	var sleeve_count:=0
	var outside:=.0
	for skin in vertices:
		# First measure the rigid wrist as a control. Then bend the proximal
		# segment and pass it through the same tapered opening as the shader.
		var wrist:=skin+Vector3(.031,0.,-.009)*smoothstep(.026,.086,skin.z)
		var p:Vector3=inverse*(wrist-pivot)
		if p.z>=.002 and p.z<.043:
			outside=maxf(outside,Vector2(p.x/.032,p.y/.025).length())
		p=p.lerp(skin-Vector3(.001,.033,.078),smoothstep(.044,.079,skin.z))
		var sleeve:=Vector2(.027,.019).lerp(Vector2(.021,.014),smoothstep(.002,.023,p.z))
		var excess:=maxf(.0,(Vector2(p.x,p.y)/sleeve).length()-1.)
		var compression:=1.+excess*smoothstep(-.012,.001,p.z)*smoothstep(.033,.046,skin.z)
		if p.z<.002 or p.z>.043: continue
		sleeve_count+=1
		high=maxf(high,Vector2(p.x/.030,p.y/.023).length()/compression)
	if outside>1.: vulnerable+=1
	limit=maxf(limit,outside)
	worst=maxf(worst,high)
	trials+=1
	verify(sleeve_count>40 and high<=1.,"Wrist protrudes through shirt in %s (%.3f)"%[tag,high])

func run()->void:
	root.size=Vector2i(1920,1080)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var desk=load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	for key in ["red","beige"]:
		var p:Dictionary=desk._phones[key]
		for start in ["seated","pickup","standing"]:
			Seat.seat(cam)
			if start=="standing":
				cam.global_position=Vector3(.11*p.side,1.51,1.24)
				cam.fov=63.
			if start!="seated": cam.look_at(p.handset.global_position)
			for held in [true,false]:
				desk.sync({"hands":true,"receiver":key if held else ""})
				for frame in 38:
					desk._process(1./60.)
					if p.arm.visible and (frame%3==1 or frame in [8,16,24]):
						sample(p.arm,"%s %s %s %d"%[key,start,held,frame])
	verify(vertices.size()>150 and trials>120,"Coverage includes both wrists in motion")
	print("Cuff / ",trials," poses / ",vertices.size()," samples per pose / ",vulnerable," rigid exposures / peak rigid %.3f fitted %.3f"%[limit,worst]," / ",checks," checks / ",failures," failures")
	desk.queue_free()
	cam.queue_free()
	await process_frame
	quit(int(failures>0))
