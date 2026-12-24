extends RefCounted
## Pictures of Alice Dunn's house for tools/kit/look.gd. Her floor is .36 high, the eye 1.51 above it.
const HIDE := ["shards","wet_mat","alice","given","drawn"]
const VIEWS := {
	"k1_in":{"from":Vector3(.75,1.87,-7.45),"to":Vector3(.1,1.25,-4.),"fov":75.,"hide":HIDE,"state":""},
	"k2_table":{"from":Vector3(-.2,1.87,-5.6),"to":Vector3(1.6,1.45,-4.95),"fov":70.,"hide":HIDE,"state":""},
	"k3_icebox":{"from":Vector3(.7,1.87,-5.2),"to":Vector3(-1.5,1.35,-7.4),"fov":70.,"hide":HIDE,"state":""},
	"k4_sink_torch":{"from":Vector3(-.2,1.87,-5.7),"to":Vector3(1.6,1.45,-6.7),"fov":70.,"torch":true,"hide":HIDE,"state":""},
	"k5_phone":{"from":Vector3(-.4,1.87,-5.2),"to":Vector3(-1.8,1.4,-6.2),"fov":65.,"torch":true,"hide":HIDE,"state":""},
	"k6_chart":{"from":Vector3(-1.38,1.8,-6.45),"to":Vector3(-1.41,1.55,-7.02),"fov":60.,"torch":true,"hide":HIDE,"state":""},
	"s1_up":{"from":Vector3(-2.4,1.87,-5.3),"to":Vector3(-2.4,3.0,-3.),"fov":75.,"torch":true,"hide":HIDE,"state":""},
	"s2_door":{"from":Vector3(-2.45,4.45,-2.1),"to":Vector3(-1.95,3.5,-1.0),"fov":70.,"hide":HIDE,"state":""},
	"p1_in":{"from":Vector3(.5,1.87,-4.3),"to":Vector3(-.4,1.2,-1.),"fov":75.,"hide":HIDE,"state":""},
	"p2_stair":{"from":Vector3(.6,1.87,-1.9),"to":Vector3(-1.9,1.35,-3.4),"fov":70.,"torch":true,"hide":["shards","wet_mat","given","drawn"],"state":""},
	"p3_boots":{"from":Vector3(.2,1.87,-1.9),"to":Vector3(.9,.7,-.1),"fov":65.,"hide":["shards","wet_mat","alice","given","drape"],"state":"b"},
}
