shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Everything from the far edge of the flood to the cloud, on one sheet. The
// strips are laid over each other here and not drawn one by one: their edges
// stay as soft as they were baked, the air between them is in the right place,
// and the flood finds them in the picture it mirrors.
#include "res://storm/night.gdshaderinc"
#include "res://storm/night_cloud.gdshaderinc"
#include "res://storm/night_valley.gdshaderinc"
// Horizontal road positions of Bus 7 and Medic 3, visibility and beacon level.
uniform vec4 traffic = vec4(0.);
uniform float beacon = 1.;		// Red lamps on the mast (storm.gd _process)

void vertex() {
	NIGHT_VERTEX
}

// A few minutes of arc through wet glass.
float marker(vec2 d) {
	float radius = dot(d,d);
	return exp(-34.*radius)+.12*exp(-5.*radius);
}

// Lamps on the ridge road, in metres on the cylinder the road was laid out on.
// open is what the trees in front of the road leave. They stand thin enough for
// a lamp to be seen through them. damp is the mist about it.
vec3 road_light(vec2 at, float open, float damp) {
	float y = at.y-15.84-.044*at.x-.067*sin(.91*at.x);
	if (abs(y)>2.1 || at.x<-.54 || at.x>22.) return vec3(0.);
	vec3 light = vec3(0.);
	if (traffic.x>0.) {
		vec2 bus = vec2(at.x-traffic.x,y);
		// Three high clearance lamps, one low red marker and the wash
		// across the road ahead. The carriage stays dark between them.
		light += vec3(1.7,.62,.06)*(marker(bus-vec2(-1.27,.72))+marker(bus-vec2(-.27,.72))+marker(bus-vec2(.73,.72)))*open;
		light += vec3(1.5,.03,.006)*marker(bus-vec2(-1.27,.24))*open;
		light += vec3(2.4,1.9,1.1)*marker(bus-vec2(1.226,.31))*open;
		vec2 beam = (bus-vec2(2.16,.18))*vec2(.71,4.3);
		light += vec3(.12,.10,.05)*damp*exp(-dot(beam,beam));
	}
	if (traffic.y>0.) {
		vec2 medic = vec2(at.x-traffic.y,y);
		// A mechanical rotor behind a ruby dome. Reduced flashes keep the
		// light constant while the truck follows the same road.
		light += vec3(2.6,.05,.02)*marker(medic-vec2(.037,.67))*traffic.w*open;
		light += vec3(2.,2.2,2.2)*marker(medic-vec2(.952,.27))*open;
		vec2 haze = (medic-vec2(0.,.716))*vec2(.73,1.32);
		light += vec3(.18,.006,.002)*traffic.w*damp*exp(-dot(haze,haze));
	}
	return light*traffic.z;
}

// Wet timber. baked is a texel of a strip, side the way its green light came from.
vec3 timber(vec3 baked, vec3 ray, vec3 side) {
	float open = baked.r*baked.r*1.6;
	float turned = baked.g*baked.g*1.6;
	vec3 up = normalize(vec3(-ray.x*.7,1.,-ray.z*.7));
	vec3 light = night_dome(up)*open;
	light += NIGHT_BOLT*(storm_state.x*.15*turned*max(0.,dot(side,storm_bolt.xyz)));
	return vec3(.024,.030,.022)*light;
}

void fragment() {
	NIGHT_CLIP
	vec3 way = night_point-night_eye;
	vec3 ray = normalize(way);
	float pixel = max(length(dFdx(ray)),length(dFdy(ray)));
	vec3 flat_ = normalize(vec3(ray.x,0.,ray.z));
	vec3 right = vec3(-flat_.z,0.,flat_.x);
	// What the air sends back from low down in that direction.
	vec3 air = night_deck(normalize(vec3(flat_.x,max(.03,ray.y*.5),flat_.z)));
	vec3 sum = vec3(0.);
	float left = 1.;
	vec3 at = valley_meet(night_eye,ray,VALLEY_SHORE);
	if (abs(at.x)<VALLEY_SIDE) {
		vec4 near = valley_shore(at,pixel);
		if (near.a>.004) {
			float clear = night_clear(night_eye,night_eye+way*(valley_far(near.b,60.,340.)/length(way.xz)));
			sum += (timber(near.rgb,ray,-right)*clear+air*(.62*(1.-clear)))*near.a;
			left -= near.a;
		}
		at = valley_meet(night_eye,ray,VALLEY_HILLS);
		if (left>.01) {
			vec4 hill = vec4(0.);
			vec3 seen = vec3(0.);
			vec3 lit = air*.7;
			float torn = 0.;
			if (at.y<.262) {
				vec3 on = valley_meet(night_eye,ray,VALLEY_RAGS);
				vec2 uv = vec2(on.x*.62+TIME*.0011,valley_row(on.y,1608.,432.,.030,.225));
				vec4 rag = textureLod(valley,uv,valley_lod(pixel));
				rag.rg *= smoothstep(.030,.060,on.y)*(1.-smoothstep(.170,.225,on.y));
				// One scrap in front of the spur, another between it and the last ridge.
				lit = air*(.58+.38*rag.b);
				torn = rag.g;
				sum += lit*(rag.r*.62*left);
				left *= 1.-rag.r*.62;
				hill = valley_hills(at,pixel);
				float far = valley_far(hill.b,260.,1000.);
				float clear = night_clear(night_eye,night_eye+way*(far/length(way.xz)));
				seen = timber(hill.rgb,ray,-right)*clear+air*(.62*(1.-clear));
				seen = mix(seen,lit,rag.g*.75*smoothstep(430.,620.,far));
				if (traffic.z>0.) seen += road_light(vec2(99.8*sin(at.x),VALLEY_EYE+99.8*at.y),(.52+.48*smoothstep(360.,378.,far))*(1.-rag.r*.5),.4+rag.g);
			}
			vec2 relay = valley_relay(night_eye,ray);
			if (abs(relay.x)<17.) {
				vec3 steel = valley_mast(relay,pixel);
				steel.z *= (1.-valley_front(hill))*left;
				if (steel.z>.002) {
					float clear = night_clear(night_eye,night_eye+way*(240./length(way.xz)));
					vec3 paint = mix(vec3(.26,.27,.27),vec3(.24,.045,.022),steel.y);
					sum += (paint*(steel.x*steel.x)*night_dome(vec3(-flat_.x*.8,.6,-flat_.z*.8))*clear+air*(.62*(1.-clear)))*steel.z;
					left -= steel.z;
				}
				sum += vec3(1.,.042,.012)*(valley_beacon(relay)*beacon*(1.-.8*valley_front(hill))*(.45+.55*storm_state.z+torn));
			}
			sum += seen*(hill.a*left);
			left *= 1.-hill.a;
		}
	} else {
		at = valley_meet(night_eye,ray,VALLEY_WALL);
		vec4 near = valley_wall(at,pixel);
		float clear = night_clear(night_eye,night_eye+way*(valley_far(near.b,40.,180.)/length(way.xz)));
		sum += (timber(near.rgb,ray,right)*clear+air*(.62*(1.-clear)))*near.a;
		left -= near.a;
	}
	if (left>.01) {
		Cloud deck = night_cloud(ray,pixel,cloud_ruffle(ray));
		if (channel.w>0.) deck.light += cloud_channel(ray,pixel,deck.clear);
		sum += deck.light*left;
	}
	ALBEDO = night_film_grain(sum+night_glare(night_eye,night_eye+ray*170.),FRAGCOORD.xy);
}
