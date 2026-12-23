extends "res://town/place.gd"
## Ninety metres of county road through timber, to see and to measure what
## open_air.gd can do.

const OpenAir := preload("res://town/open_air.gd")
var air := OpenAir.new()
var road

func build() -> void:
	add_child(air)
	air.build(self)
	road = air.road([Vector3(0.,0.,38.),Vector3(-.6,0.,14.),Vector3(1.6,.35,-14.),Vector3(9.,1.5,-46.),Vector3(22.,2.,-72.)],{"right":"bank"})
	road.turnout(30.,46.,road.LEFT,3.6)
	air.river([road.beside(2.,5.8)+Vector3.UP*.18,road.beside(30.,5.8)+Vector3.UP*.16,road.beside(60.,5.8)+Vector3.UP*.12],1.5,.7)
	var poles := []
	for d: float in [4.,37.,70.,104.]: poles.append(air.pole(road.beside(d,-7.6),road.across(d,-7.6),0 if d==37. else -1))
	air.wires(poles)
	air.mailbox(road.beside(44.,-6.4),road.across(44.,-6.4),"FITCH  118")
	air.sign("cider_bridge",road.beside(58.,4.9),road.facing(58.))
	air.sign("mile 14",road.beside(50.,4.7),road.facing(50.))
	air.sign("high_water",road.beside(78.,-4.9),road.facing(78.))
	air.barricade(road.beside(96.,1.6),road.facing(96.),2.44,1)
	# With the road on its right hand.
	air.rail([84.,82.,80.,78.,76.,74.,72.,70.].map(func(d: float) -> Vector3: return road.beside(d,4.7)))
	air.tree("fir",road.beside(26.,-6.8),.8)
	var posts := []
	for i in 9: posts.append(road.beside(6.+i*2.6,-9.))
	air.fence(posts)
	road.dip(98.,118.,1.1)
	var low: Vector3 = road.at(108.).origin
	air.pond(Rect2(low.x-24.,low.z-14.,48.,28.),low.y-.62,Vector2(.5,.1),{"murk":1.2})
	air.sunk_lamp(2,low+Vector3(-1.,-.9,0.),low.y-.62)
	air.clearing(road.at(45.).origin,Vector2(110.,17.),PI/2.)
	air.haze(1.,.25,-.4,1.2)
	exit(self,road.beside(2.,0.)+Vector3.UP,Vector3(6.,2.,.6),"sample_road>station")

func enter(_way: String) -> Dictionary:
	return {"at":road.beside(8.,1.5)+Vector3.UP*.03,"yaw":0.}
