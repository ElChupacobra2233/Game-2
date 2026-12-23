extends RefCounted
## Bellwether Elementary in metres. Local to the place: +x east, -z north, y up.
## The bus loop lies at y 0. The corridor lies three steps lower and is flooded.
## Boxes are x0,x1, y0,y1, z0,z1.

const FLOOR := -.54			# corridor, passage, office, lobby
const WATER := -.06			# 48 cm in the corridor, 12 in the kindergarten
const NURSERY := -.18
const TOP := 2.36			# ceilings: 2.9 m over the corridor

const FLOORS := {
	"yard": [-8.1,28.,-.3,0.,5.4,27.],
	"side": [16.3,28.,-.3,0.,-7.,5.4],
	"landing": [13.,16.3,-.8,0.,-1.3,1.3],
	"closet": [14.5,16.1,-.8,0.,-2.9,-1.3],
	"step_1": [12.7,13.,-.8,-.18,-1.3,1.3],
	"step_2": [12.4,12.7,-.8,-.36,-1.3,1.3],
	"corridor": [-13.,13.,-.8,-.54,-1.3,1.3],
	"passage": [-13.,-10.6,-.8,-.54,1.3,7.4],
	"step_3": [-13.,-10.6,-.8,-.36,6.7,7.],
	"sill": [-13.,-10.6,-.8,-.18,7.,7.42],
	"nursery": [-15.2,-8.2,-.8,-.18,7.4,13.4],
	"lobby": [-2.,1.,-.8,-.54,1.3,5.3],
	"office": [4.,9.,-.8,-.54,1.3,5.3],
}
const WALLS := {
	"north": [-13.,14.5,-.54,2.36,-1.5,-1.3],
	"closet_jamb_w": [14.5,14.8,0.,2.36,-1.5,-1.3],
	"closet_jamb_e": [15.7,16.3,0.,2.36,-1.5,-1.3],
	"closet_head": [14.8,15.7,2.05,2.36,-1.5,-1.3],
	"closet_n": [14.3,16.3,0.,2.36,-3.1,-2.9],
	"closet_w": [14.3,14.5,0.,2.36,-2.9,-1.5],
	"closet_e": [16.1,16.3,0.,2.36,-2.9,-1.5],
	"west": [-13.2,-13.,-.54,2.36,-1.5,7.4],
	"door_n": [16.1,16.3,0.,2.36,-1.3,-.5],
	"door_s": [16.1,16.3,0.,2.36,.5,5.5],
	"door_head": [16.1,16.3,2.1,2.36,-.5,.5],
	"landing_s": [9.,16.1,-.54,2.36,1.3,1.5],
	"office_win_e": [8.4,9.,-.54,2.36,1.3,1.5],
	"office_sill": [6.,8.4,-.54,.45,1.3,1.5],
	"office_lintel": [6.,8.4,1.6,2.36,1.3,1.5],
	"office_win_w": [5.2,6.,-.54,2.36,1.3,1.5],
	"office_head": [4.3,5.2,1.51,2.36,1.3,1.5],
	"office_jamb": [1.,4.3,-.54,2.36,1.3,1.5],
	"office_w": [3.8,4.,-.54,2.36,1.5,5.3],
	"office_e": [9.,9.2,-.54,2.36,1.5,5.3],
	"lobby_w": [-2.2,-2.,-.54,2.36,1.3,5.3],
	"lobby_e": [1.,1.2,-.54,2.36,1.5,5.3],
	"south_w": [-10.6,-2.2,-.54,2.36,1.3,1.5],
	"passage_e": [-10.6,-10.4,-.54,2.36,1.5,7.4],
	"front_w": [-10.4,-1.5,-.54,3.2,5.3,5.5],
	"front_e": [.5,16.3,-.54,3.2,5.3,5.5],
	"front_doors": [-1.5,.5,-.54,2.3,5.3,5.42],
	"front_head": [-1.5,.5,2.3,3.2,5.3,5.5],
	"sun_w": [-15.4,-12.4,-.54,2.36,7.4,7.6],
	"sun_e": [-11.2,-8.,-.54,2.36,7.4,7.6],
	"sun_head": [-12.4,-11.2,1.72,2.36,7.4,7.6],
	"nursery_w": [-15.4,-15.2,-.54,2.36,7.6,13.6],
	"nursery_s": [-15.4,-8.,-.54,2.36,13.4,13.6],
	"nursery_e_n": [-8.2,-8.,-.54,2.36,7.6,9.],
	"nursery_e_s": [-8.2,-8.,-.54,2.36,11.8,13.4],
	"nursery_sill": [-8.2,-8.,-.54,.65,9.,11.8],
	"nursery_lintel": [-8.2,-8.,1.95,2.36,9.,11.8],
}
const CEILINGS := {
	"over_main": [-13.2,16.3,2.36,2.5,-3.1,5.5],
	"over_nursery": [-15.4,-8.,2.36,2.5,5.5,13.6],
}
## Nobody leaves the ground there is. Not seen.
const FENCES := {
	"east": [28.,28.2,0.,3.,-7.,27.],
	"south": [-8.,28.,0.,3.,27.,27.2],
	"west": [-8.2,-8.,0.,3.,13.6,27.],
	"side": [16.1,16.3,0.,3.,-7.,-3.1],
	"corner": [-8.3,-8.1,0.,3.,5.3,7.6],
	"back": [16.3,28.,0.,3.,-7.2,-7.],
}

## The painted ground outside, and what of it the building takes: x, x, z, z.
const YARD := [-44.,64.,-34.,50.]
const HOUSE := [[-15.4,16.3,-3.1,5.5],[-15.4,-8.,5.5,13.6]]
const LAMP := Vector3(3.,6.85,15.6)	# bake.py knows it too.

const TRUCK := Vector3(9.,0.,22.)
const KITCHEN := Vector3(16.2,0.,0.)
const SWITCH := Vector3(15.3,1.3,-2.84)
const SHOCK_X := 13.02		# west of this the water is alive
const COUNTER := .525
const RECEIVER := Vector3(6.56,COUNTER+.004,2.088)
const DRAWING := Vector3(-14.22,WATER+.003,11.66)	# Where it comes to rest on the water before his door.
const CARD := Vector3(-8.866,.75,10.16)
const BENCH := Vector3(-14.95,-.04,10.5)	# the foot of the three cupboards
const BOY := Vector3(-14.95,-.016,11.355)	# in the back corner away from his flashlight
const CUPBOARD := [Vector3(-15.,.45,9.3),Vector3(-15.,.45,10.5),Vector3(-15.,.45,11.7)]

## What stands there and never moves: fixture of things.py, x, y, z, turn in
## degrees. bake.py puts it into still.glb together with its shade.
const STILL := [
	["pipe",0.,0.,0.,0.],
	["switch",15.3,1.3,-2.9,0.],
	["rail_0",-9.6,.6,-1.3,0.],["rail_1",-8.4,.6,-1.3,0.],["rail_2",-7.2,.6,-1.3,0.],
	["rail_3",-6.,.6,-1.3,0.],["rail_4",-4.8,.6,-1.3,0.],["rail_5",-3.6,.6,-1.3,0.],
	["rail_6",-9.6,.6,1.3,180.],["rail_7",-8.4,.6,1.3,180.],["rail_8",-7.2,.6,1.3,180.],
	["rail_9",-6.,.6,1.3,180.],["rail_10",-4.8,.6,1.3,180.],["rail_11",-3.6,.6,1.3,180.],
	["exit",-12.96,1.95,0.,0.],
	["speaker",3.2,2.06,-1.3,0.],["speaker",-8.2,2.06,8.3,-90.],
	["classroom",10.6,-.54,-1.298,0.],["classroom",3.4,-.54,-1.298,0.],["classroom",-1.2,-.54,-1.298,0.],
	["classroom",-6.,-.54,-1.298,0.],["classroom",2.4,-.54,1.298,180.],
	["fountain",-2.45,-.54,1.298,180.],
	["alarm",5.6,2.,-1.3,0.],
	["globe",10.,2.36,0.,0.],["globe",4.,2.36,0.,0.],["globe",-2.,2.36,0.,0.],["globe",-8.,2.36,0.,0.],
	["globe",-11.8,2.36,9.9,0.],
	["phone",6.4,.525,1.86,0.],
	["notice",9.8,1.05,1.297,180.],["bell",10.15,1.05,1.297,180.],["menu",10.5,1.03,1.297,180.],
	["sun",-11.8,2.035,7.397,180.],["plate_k",-12.62,1.15,7.397,180.],
	["chair",-13.1,-.18,9.55,17.],["chair",-11.75,-.18,9.55,-11.],["chair",-10.4,-.18,9.55,160.],
	["chair",-13.1,-.18,11.3,186.],["chair",-11.75,-.18,11.3,52.],["chair",-10.4,-.18,11.3,160.],
	["table",-11.75,-.18,12.55,0.],
	["cage",-8.62,.54,10.4,-90.],
	["cupboards",-14.95,-.04,10.5,0.],
	["alphabet",-15.197,1.62,10.45,90.],["line",-9.72,2.02,7.6,0.],["board",-11.6,1.30,13.397,180.],
	["shelf",-14.35,-.18,7.6,0.],["chain",-11.7,2.33,10.4,-39.],["cork",-3.65,1.36,-1.3,0.],
	["clock",6.9,1.78,5.297,180.],["clock",-14.1,2.05,13.397,180.],["files",8.68,-.54,5.297,180.],["files",8.18,-.54,5.297,180.],["boxes",4.003,1.12,3.5,90.],
	["mic",7.95,.525,1.78,15.],
	["front",-.5,0.,5.5,0.],["window_0",3.6,1.62,5.5,0.],["window_1",7.8,1.62,5.5,0.],["window_0",12.,1.62,5.5,0.],["window_1",-5.2,1.62,5.5,0.],
	["sash",-8.1,1.3,10.4,90.],["coping",4.2,3.2,5.42,0.],["coping_side",16.24,2.5,1.2,90.],["coping_side",-8.06,2.5,9.6,90.],["spout",16.3,-.02,4.6,90.],["spout",1.55,.1,5.5,0.],
	["bin",17.,0.,-2.3,0.],["bin",17.1,0.,-1.72,40.],["crate",16.75,0.,2.2,86.],["flag",3.5,0.,12.,0.],["bag",16.95,0.,.93,-20.],
	["counter",7.2,-.54,1.8,0.],["stand",-8.62,-.18,10.4,0.],["plinth",-14.95,-.18,10.5,0.],
]

static func centre(b: Array) -> Vector3:
	return Vector3(b[0]+b[1],b[2]+b[3],b[4]+b[5])*.5
static func size(b: Array) -> Vector3:
	return Vector3(b[1]-b[0],b[3]-b[2],b[5]-b[4])
