extends RefCounted
## Pictures of the old exchange for tools/kit/look.gd. The eye is 1.51 above the floor.
const VIEWS := {
	"coats":{"from":Vector3(1.1,1.51,-1.1),"to":Vector3(-1.,1.25,-2.9),"fov":70.},
	"coats_late":{"from":Vector3(1.1,1.51,-1.1),"to":Vector3(-1.,1.25,-2.9),"fov":70.,"power":Vector4(1.,0.,0.,0.),"torch":true},
	"door":{"from":Vector3(.4,1.51,-.9),"to":Vector3(4.4,1.2,-3.4),"fov":70.},
	"room":{"from":Vector3(3.,1.51,-2.2),"to":Vector3(7.6,1.0,-4.9),"fov":70.},
	"seat":{"from":Vector3(6.24,1.51,-3.95),"to":Vector3(6.24,1.02,-4.95),"fov":70.},
	"close":{"from":Vector3(6.24,1.30,-4.36),"to":Vector3(6.24,1.08,-4.95),"fov":60.},
	"desk":{"from":Vector3(6.22,1.42,-4.15),"to":Vector3(6.20,.78,-4.66),"fov":60.},
	"torch":{"from":Vector3(3.,1.51,-1.2),"to":Vector3(3.6,.9,-4.9),"fov":70.,"torch":true},
}
