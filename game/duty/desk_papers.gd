extends Node3D
## Both pieces of evidence have their own colliders and the same backing
## store as their matching pages in the log or on the county board.
var survey:=preload("res://art/desk_map.gd").new()
var clipboard:=preload("res://duty/clipboard.gd").new()

func _ready()->void:
	name="FieldCopies"
	survey.layout()
	add_child(survey)
	clipboard.position=survey.LOG_ORIGIN
	clipboard.rotation.y=survey.LOG_TURN
	add_child(clipboard)

func sync(state:Dictionary)->void:
	var title:bool=state.get("title",false)
	survey.light(state.get("lamp",true) and state.get("power",true))
	survey.sync([] if title else state.get("markers",[]),{} if title else state.get("field",{}))
	clipboard.sync("" if title else state.get("notes",""), null if title else state.get("context",{}).get("seen"))
	clipboard.model.get_node("Pencil").visible=not state.get("writing",false)
