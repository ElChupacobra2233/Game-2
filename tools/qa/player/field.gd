extends "play.gd"
## Enter through the desk, check the source at the wall, then restore at the
## chair. All positions, views and flags are consequences of player inputs.
const TARGETS:={
	"Ridge":Vector2(.506,.235), "Pine":Vector2(.64,.381),
	"Quarry":Vector2(.57,.754), "Cider":Vector2(.537,.50)
}

func default_controls() -> bool: return true

func aim_field(area:String) -> bool:
	var field=game.papers.survey
	var target:Vector3=field.to_global(field.point(TARGETS[area]))
	await glance(target-game.player.camera.global_position)
	return check(game.player.target=="map","Aim at "+area+" on the folded survey")

func reconcile(places:Array) -> bool:
	await frames(4)
	var markers:Array=game.items.markers
	var survey=game.papers.survey
	if not check(markers.size()==places.size(),"Pin count on the chart"): return false
	if not check(survey.marks.size()==places.size(),"Matching marks on field survey"): return false
	if not check(game.station._pinboard.get_child_count()==places.size(),"Matching tacks on the wall"): return false
	for i in places.size():
		var uv:=Vector2(markers[i][0],markers[i][1])
		check(uv.distance_to(TARGETS[places[i]])<.015,"Correct location "+places[i])
		check(survey.marks[i].is_equal_approx(uv),"Desk mark tracks "+places[i])
		var thumbtack:Vector3=game.station._pinboard.get_child(i).position
		var spot:=Vector2(.5+thumbtack.x/2.37,.5-thumbtack.y/1.58)
		check(spot.is_equal_approx(uv),"Wall tack tracks "+places[i])
	var expected:String=places[-1] if places.size() else "none"
	return check(game.shift.state.pin==expected,"Most recent mark is "+expected)

func exercise_scene() -> void:
	if pad: await press(JOY_BUTTON_A)
	else: await choose("new")
	await frames(430)
	if not check(game.in_game and game.player.seated,"New shift at the chair"): return
	await capture("seat")
	for area in TARGETS:
		if not await aim_field(area): return
	await capture("paper")
	await use()
	if not check(game.modal=="map" and game.documents.active=="map","Lift field chart at the desk"): return
	if not await reconcile([]): return
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	check(game.documents.reading and game.documents.typescript.text.contains("Nov. 16, 1965"),"Read the older survey note")
	if pad: await press(JOY_BUTTON_Y)
	else: await tap(KEY_T)
	var selected:=[]
	for area in TARGETS:
		if not await mark_paper(TARGETS[area]): return
		selected.append(area)
		if not await reconcile(selected): return
	await capture("pins")
	await quicksave()
	await dismiss()
	if not await aim_field("Cider"): return
	await capture("ink")
	if not await interact("notes"): return
	if not check(game.modal=="notes","Open adjacent clipboard"): return
	await dismiss()
	if not await interact("crt"): return
	await dismiss()
	if not await walk(1.94,1.27) or not await interact("map"): return
	if not check(game.documents.active=="map" and not game.player.seated,"Check field marks after standing and walking to the wall"): return
	if not await reconcile(selected): return
	for area in ["Quarry","Cider","Pine","Ridge"]:
		if not await mark_paper(TARGETS[area]): return
		selected.erase(area)
		if not await reconcile(selected): return
	await dismiss()
	await load_manual()
	if not check(game.modal=="map" and game.player.seated,"Restore the chart at the desk"): return
	if not await reconcile(TARGETS.keys()): return
	await dismiss()
	for area in TARGETS:
		if not await aim_field(area): return
