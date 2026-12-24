// Where the operator's flashlight is. Told once, for whoever includes both
// world/torch.gdshaderinc and storm/night.gdshaderinc. torch.gd sets them.
#ifndef TORCH_AT_INCLUDED
#define TORCH_AT_INCLUDED
global uniform vec4 torch_at;		// Where the lens is, and how bright: 0 is off.
global uniform vec4 torch_along;	// Axis of the beam, and the roll of the hand.
#endif
