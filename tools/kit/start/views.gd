extends RefCounted
## Pictures of NAME for tools/kit/look.gd. The eye of the player is 1.51 above the floor.
const VIEWS := {
	"door":{"from":Vector3(2.,1.51,4.6),"to":Vector3(1.2,.8,1.4),"fov":70.},
	"door_torch":{"from":Vector3(2.,1.51,4.6),"to":Vector3(1.2,.8,1.4),"fov":70.,"torch":true},
	"table":{"from":Vector3(1.9,1.35,2.5),"to":Vector3(1.1,.78,1.5),"fov":55.},
	"dark":{"from":Vector3(2.,1.51,4.6),"to":Vector3(3.4,1.2,0.),"fov":70.,"torch":true,"power":Vector4(0.,0.,0.,0.)},
}
