extends RefCounted
## A kitchen chair, painted white long ago. It stands where every drive begins, a little
## nearer each time, and on the walk home under her window. Nobody ever speaks of it.

const Batch := preload("res://storm/batch.gd")
const Plain := preload("res://town/ride/plain.gd")

## It stands on at and looks along its -z.
static func make(air, parent: Node3D, blanket := false, film := 5.) -> Node3D:
	var it := Node3D.new(); it.name = "Chair"; parent.add_child(it)
	var wood := Batch.new()
	var pale := Color(.60,.58,.51)
	var worn := Color(.50,.47,.40)
	for x: float in [-.18,.18]:
		wood.rod(Vector3(x*1.08,0.,.21),Vector3(x,.45,.17),.017,worn,8,.020)
		wood.rod(Vector3(x,.45,.17),Vector3(x*1.04,.96,.255),.020,pale,8,.014)
		wood.rod(Vector3(x*1.12,0.,-.20),Vector3(x*1.05,.45,-.17),.015,worn,8,.021)
		wood.rod(Vector3(x*1.10,.20,.19),Vector3(x*1.10,.17,-.19),.010,worn,6)
	wood.rod(Vector3(-.195,.25,-.187),Vector3(.195,.25,-.187),.011,worn,6)
	wood.box(Vector3(0.,.462,-.005),Vector3(.42,.026,.41),pale)
	# Three slats, and the middle one hangs at one end.
	var lean := Basis(Vector3.RIGHT,.165)
	wood.box(Vector3(0.,.615,.198),Vector3(.345,.050,.014),pale,lean)
	wood.box(Vector3(.006,.742,.220),Vector3(.345,.050,.014),pale,lean*Basis(Vector3.BACK,.13))
	wood.box(Vector3(0.,.895,.244),Vector3(.385,.085,.016),pale,lean)
	Plain.add(air,it,wood.mesh(),"Wood",{"rough":.5,"grain":1.,"film":film})
	if blanket:
		var wool := Batch.new()
		for k in 3: wool.box(Vector3(.004*k,.489+k*.026,-.03),Vector3(.35-.012*k,.024,.27-.01*k),Color(.23,.24,.25),Basis(Vector3.UP,.05*k))
		Plain.add(air,it,wool.mesh(),"Blanket",{"rough":.95})
	return it
