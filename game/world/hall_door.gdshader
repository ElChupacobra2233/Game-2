shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_material.gdshaderinc"
// One sheet for the leaf and one for the plate that the boots hit. The plate
// is marked by its second set of coordinates, which start at one.
uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D plate_relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D runoff : filter_linear_mipmap, repeat_enable;
uniform float glow = .42;	// Bounce of the wet floor on the kick plate.
uniform vec4 storm = vec4(.85,.38,.0,1.);

void fragment() {
	vec3 g = normalize(hall_normal);
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	bool shoe = UV2.x>.5;
	vec2 at = hall_lay(p,g);
	vec4 pores = hall_grit(at,dFdx(at),dFdy(at));
	// Metres in one pixel. Beads and the bright lip of the plate are smaller than
	// that from across the hall: there they run together into one soft streak.
	float foot = max(length(dFdx(p)),length(dFdy(p)));
	float near = 1.-smoothstep(.0014,.0038,foot);
	vec4 paint, shape;
	float sharp = -.5*near, metal = .0;
	if (shoe) {
		vec2 uv = UV2-vec2(1.,0.);
		paint = texture(plate,uv,sharp);
		shape = texture(plate_relief,uv,sharp);
		metal = .15+.75*shape.b;
	} else {
		paint = texture(surface,UV,sharp);
		shape = texture(relief,UV,sharp);
		paint.rgb *= vec3(1.,.96,.88);	// The green has gone olive with smoke.
	}
	// The leaf faces the hall: its left is the +X side of the room.
	vec2 slope = shape.rg*2.-1.;
	// Spray comes in under the sweep and stands on the plate in beads. More of
	// it gets past the glazing at three places and runs down the panel.
	float height = .07+.13*storm.y;
	vec4 beads = texture(runoff,vec2(p.x*.62+.5,(1.215-p.y)*.74+.06),mix(3.2,-.5,near));
	vec3 aside = (p.xxx-vec3(-.291,-.062,.214))/vec3(.021,.034,.016);
	float seeps = min(dot(exp(-aside*aside),smoothstep(vec3(.35,.72,.50),vec3(1.10),p.yyy)),1.);
	float runs = beads.b*seeps*step(p.y,1.2)*smoothstep(.1,.9,storm.x);
	float wet = (1.-smoothstep(height,height+.30,p.y-.10*pores.z))*(.35+.65*storm.x);
	slope += (beads.rg*2.-1.)*.5*max(runs,.6*wet)*mix(.2,1.,near);
	wet = max(wet,runs);
	slope += pores.xy*mix(.05,.025,float(shoe))*(1.-wet);
	// Boots and mops have rounded the plate's upper edge and keep it bright.
	float lip = shoe ? smoothstep(.0042+.7*foot,.0022,.251-p.y)*.0036/(.0036+.7*foot) : 0.;
	lip *= .06+.52*smoothstep(.36,.70,texture(grit,vec2(p.x*1.7,.37),mix(1.5,-1.,near)).z+.20*exp(-pow((p.x-.10)/.17,2.)));
	slope = mix(slope,vec2(slope.x*.4,.17),lip);
	metal = mix(metal,.95,lip);
	vec3 n = hall_bump(g,vec2(-slope.x,slope.y),v);
	vec3 albedo = mix(hall_linear(paint.rgb)*(1.+.10*pores.z)*mix(1.,.62,wet*(1.-metal)),vec3(.30,.27,.23),.8*lip);
	float rough = mix(clamp(mix(paint.a+.07*pores.w,.13,.72*wet),.08,.95),.30,lip);
	float tight = rough;
	rough = hall_spread(g,rough);
	float cavity = shape.a;
	hall_base = albedo*(1.-metal)*cavity;
	hall_mirror = mix(vec3(.04),albedo,metal);
	float open = shoe ? cavity : hall_shut(cavity,dot(n,v),rough);
	hall_seen = hall_shade_metal(p,g,n,v,CAMERA_POSITION_WORLD,albedo*cavity/open,rough,tight,metal,.26,open);
	if (shoe) {
		// The plate looks down on the wet tiles that the gap under it lights.
		// It was brushed along its length, so lights stand upright in it.
		vec3 r = reflect(-v,n);
		vec3 hit = p+r*p.y/max(-r.y,.05);
		float far = 1.+distance(hit,p);
		float along = .075+.13*rough*far, down = .07+.42*rough*far;
		float pool = exp(-pow(hit.x-.02,2.)/(along*along))*exp(-max(0.,7.62-hit.z)/down)*(.10+1.1*smoothstep(.25,.95,shape.b+.30*pores.z))*(.42+.90*exp(-p.y/.055));
		hall_seen += HALL_SKY*hall_struck(.25)*hall_mirror*pool*smoothstep(.02,-.12,r.y)*glow*cavity;
	}
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
