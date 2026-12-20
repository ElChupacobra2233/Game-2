extends "field_test.gd"
## An analogue stick can stop anywhere along its axis. A tighter view must
## never reduce the paper area merely because one corner hits the guard.

func run()->void:
	setup_rig()
	root.add_child(view)
	await process_frame
	for size_ in [Vector2i(1024,768),Vector2i(1280,720),Vector2i(1280,800),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size=size_
		await process_frame
		view.enter(camera,survey,hand,{},false,prefs)
		var previous:=.0
		var start:=.0
		var smallest:=INF
		for step in range(121):
			view._zoom(1.+step*.005-view.zoom)
			var ne:=view.project(Vector2.RIGHT)
			var nw:=view.project(Vector2.ZERO)
			var se:=view.project(Vector2.ONE)
			var sw:=view.project(Vector2.DOWN)
			var visible_area:=absf((se-nw).cross(sw-ne))*.5
			if step==0: start=visible_area
			require(visible_area>previous,"Paper area at %s step %d"%[size_,step])
			smallest=minf(smallest,(visible_area-previous)/start)
			previous=visible_area
			for pt:Vector2 in [ne,nw,se,sw]:
				require(root.get_visible_rect().grow(-8.).has_point(pt) and pt.y>56.,"Paper inset %s"%pt)
		require(previous>1.6*start,"Useful increase in paper area at "+str(size_))
		print(size_," surface ratio %.4f / weakest step %.5f"%[previous/start,smallest])
		view.leave()
	view.queue_free()
	desk.queue_free()
	await process_frame
	print("Chart lens / ",checks," checks / ",failures," failures")
	quit(int(failures>0))
