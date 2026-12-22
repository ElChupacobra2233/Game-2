extends SceneTree
## Check the table from floor, seat and standing height. A journal edit should
## not allocate another viewport, and no gameplay content belongs on the title.
const Traced := preload("res://../tools/station/traced.gd")
const Papers=preload("res://duty/desk_papers.gd")
const Oak=preload("res://duty/oak.gd")
const View=preload("res://duty/view.gd")
var failed:=0
var checks:=0
var sheets
var camera:=Camera3D.new()
var station:=Node3D.new()

func _init()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(what)

func ray(at:Vector3,what:String)->void:
	var from:=camera.global_position
	var query:=PhysicsRayQueryParameters3D.create(from,at+(at-from)*.25,2)
	var hit=station.get_world_3d().direct_space_state.intersect_ray(query)
	check(not hit.is_empty() and hit.collider.get_meta("action","")==what,"Collider on "+what+" from "+str(from)+" to "+str(at))

func run()->void:
	root.add_child(station)
	station.add_child(camera)
	sheets=Papers.new()
	station.add_child(sheets)
	var board=sheets.clipboard
	var survey=sheets.survey
	await physics_frame
	await physics_frame
	View.seat(camera)
	var center:Vector3=board.to_global(Vector3(0.,.0118,.0))
	for at in [View.EYE,Vector3(0.,1.51,1.24),Vector3(.35,1.503,1.05)]:
		camera.global_position=at
		if at==View.EYE:
			check(camera.is_position_in_frustum(center),"Clipboard in shot")
		for u in [.31,.47,.75]:
			for v in [.30,.55,.75]:
				ray(board.to_global(Vector3((u-.5)*.2,.012,(v-.5)*.255)),"notes")
				ray(survey.to_global(survey.point(Vector2(u,v))),"atlas")
	check(not board.leaf,"No unused viewport")
	var page:={"notes":"Pine Rest 6\nOne lamp missing","markers":[[.48,.39],[.60,.84]],"context":{"seen":{"map":1}}}
	sheets.sync(page)
	check(board.leaf.visible and board.leaf._input==page.notes,"Handwriting on paper")
	check(survey.marks.size()==2,"Both pins copied")
	var first=board.leaf
	for i in 100:
		page.notes="Dispatch log "+str(i)
		sheets.sync(page)
	check(board.leaf==first,"Edit burst reuses same sheet")
	# With glow on, a multiplied page blacks out the form and the note with it.
	check(not "blend_mul" in board.leaf.WASH.code,"Pencil leaves the bare paper alone")
	board.leaf.advance(.2)
	check(not board.leaf._pending and board.leaf._input=="Dispatch log 99","Finish final ink line")
	sheets.sync({"title":true,"notes":page.notes,"markers":page.markers})
	check(board.leaf._input.is_empty() and not board.leaf.visible,"Clear private writing")
	check(survey.marks.is_empty(),"Clear marks at title")
	sheets.sync(page)
	check(board.leaf.visible and board.leaf._input==page.notes and survey.marks.size()==2,"Restored paper")
	var table:=MeshInstance3D.new()
	table.mesh=PlaneMesh.new()
	station.add_child(table)
	var shellac=Oak.replace(table,0)
	check(shellac==table.get_surface_override_material(0),"One oak finish")
	check(Oak.GRAIN.get_size()==Vector2(2048,800) and Oak.SLOPE.get_size()==Oak.GRAIN.get_size(),"Matched material UVs")
	for part in board.model.find_children("*","MeshInstance3D",true,false):
		check(part.mesh!=null,"No empty pieces")
		for index in part.mesh.get_surface_count():
			var mat=part.get_surface_override_material(index)
			check(mat!=null,"Working finish "+part.name)
			if part.mesh.surface_get_material(index).resource_name=="Duty":
				check(mat.get_shader_parameter("form")==board.FORM,"The form is printed")
	for lamp in [true,false,true]:
		for writing in [false,true,false]:
			sheets.sync({"writing":writing,"power":lamp})
			check(board.stick.visible!=writing,"Pencil presence")
			check(board.cotton.get_shader_parameter("parked")==not writing,"Remove the soft pencil shadow as the pen lifts")
			check(Traced.takes(board.cotton) and Traced.takes(board.paint),"Single pool of amber light")
	print("Duty table ",checks," checks, ",failed," failures")
	station.queue_free()
	await process_frame
	quit(int(failed>0))
