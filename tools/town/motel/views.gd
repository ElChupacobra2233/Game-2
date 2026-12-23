extends RefCounted
## Pictures of room six: godot ... -s ../tools/kit/look.gd -- motel FOLDER [name ...]
const STAGE := "res://town/motel/room_six.gd"
const NIGHT := [["show_state","night"],["bottle",false],["work",0,0.],["open",false,0.],["green",.0],["ora",false],["receiver",false]]
const VIEWS := {
	"door":{"from":Vector3(.0,1.51,-.42),"to":Vector3(.62,.92,-4.),"fov":75.,"do":[["show_state","night"],["bottle",false],["work",0,0.],["open",false,0.],["green",0.],["ora",false]]},
	"door_torch":{"from":Vector3(.0,1.51,-.42),"to":Vector3(.62,.92,-4.),"fov":75.,"torch":true,"do":[["show_state","night"],["green",.0]]},
	"green":{"from":Vector3(.25,1.51,-1.1),"to":Vector3(.75,.85,-4.),"fov":75.,"do":[["open",true,0.],["green",1.]]},
	"bed":{"from":Vector3(.62,1.51,-2.75),"to":Vector3(-.05,.70,-4.75),"fov":75.,"do":[["open",false,0.],["green",0.]]},
	"bed_torch":{"from":Vector3(.72,1.51,-2.85),"to":Vector3(-.10,.66,-4.75),"fov":75.,"torch":true,"do":[["green",.0]]},
	"bottles":{"from":Vector3(1.0,1.51,-2.62),"to":Vector3(1.05,.62,-3.45),"fov":75.,"torch":true,"do":[["bottle",true],["work",0,0.]]},
	"collar":{"from":Vector3(1.12,1.18,-2.86),"to":Vector3(1.10,.70,-3.30),"fov":60.,"torch":true,"do":[["bottle",true],["work",3,0.]]},
	"coat":{"from":Vector3(.15,1.51,-1.35),"to":Vector3(-.75,1.15,-2.15),"fov":70.,"torch":true,"do":[["lamp",true],["green",0.]]},
	"pad":{"from":Vector3(-.60,1.16,-3.14),"to":Vector3(-.70,.655,-3.47),"fov":50.,"torch":true,"do":[["lamp",true]]},
	"seat":{"from":Vector3(.66,1.46,-2.98),"to":Vector3(.17,.44,-3.74),"fov":50.,"torch":true,"do":[["show_state","gone"],["ora",false],["lamp",true]]},
	"phone":{"from":Vector3(-.42,1.34,-2.90),"to":Vector3(-.62,.66,-3.55),"fov":60.,"torch":true,"do":[["work",3,0.]]},
	"wall":{"from":Vector3(.35,1.51,-1.2),"to":Vector3(2.7,.95,-2.3),"fov":75.,"torch":true,"do":[["green",1.]]},
	"window":{"from":Vector3(1.1,1.51,-3.0),"to":Vector3(1.55,1.12,0.),"fov":75.,"do":[["green",1.]]},
	"back":{"from":Vector3(1.0,1.51,-2.9),"to":Vector3(.35,1.12,0.),"fov":75.,"do":[["open",true,0.],["green",1.],["ora",true]]},
	"out":{"from":Vector3(-.35,1.51,-2.7),"to":Vector3(.1,1.15,0.),"fov":75.,"do":[["lamp",false],["open",true,0.],["green",1.],["ora",true]]},
	"back_torch":{"from":Vector3(1.0,1.51,-2.9),"to":Vector3(.0,.9,0.),"fov":75.,"torch":true,"do":[["lamp",true],["ora",false],["open",false,0.],["green",.0]]},
	"floor":{"from":Vector3(.2,1.51,-1.6),"to":Vector3(.15,0.,-.75),"fov":75.,"torch":true,"do":[]},
	"ceiling":{"from":Vector3(.6,1.51,-1.2),"to":Vector3(1.4,2.44,-2.7),"fov":75.,"torch":true,"do":[]},
	"bath":{"from":Vector3(1.5,1.51,-2.7),"to":Vector3(2.2,1.0,-5.),"fov":70.,"torch":true,"do":[]},
	"gone":{"from":Vector3(1.0,1.51,-2.9),"to":Vector3(.05,.55,-4.7),"fov":75.,"do":[["show_state","gone"],["open",true,0.],["green",0.],["ora",false]]},
	"gone_steps":{"from":Vector3(.0,1.51,.35),"to":Vector3(.25,.35,-3.2),"fov":75.,"do":[["show_state","gone"],["open",true,0.],["green",1.],["ora",false]]},
	"steps":{"from":Vector3(.0,1.51,.35),"to":Vector3(.25,.35,-3.2),"fov":75.,"do":[["show_state","night"],["bottle",false],["work",0,0.],["lamp",true],["open",true,0.],["green",1.],["ora",false]]},
	"gone_torch":{"from":Vector3(.55,1.51,-2.9),"to":Vector3(.12,.5,-4.4),"fov":75.,"torch":true,"do":[["show_state","gone"],["green",0.]]},
}
