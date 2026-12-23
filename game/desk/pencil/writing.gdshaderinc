// Shirt, cuff and sleeve in every pose, and the pencil. The dispatch room and
// the south hall light the same cloth, each in its own way.
#ifdef WRITING_HALL
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
#else
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
#include "res://desk/lamp_beside.gdshaderinc"
#endif

uniform sampler2D fibers : filter_linear_mipmap,repeat_enable;
uniform sampler2D dermis : filter_linear_mipmap,repeat_enable;	// Scratches in the lacquer.
uniform int part = 0;		// 2 shirt, 3 cuff, 4 wool, 5 pencil.
uniform vec3 direction = vec3(0.,0.,1.);
uniform float reach = .39;
uniform vec3 elbow = vec3(0.);
varying vec3 skin;
varying vec3 weights;

vec3 rotate_about(vec3 p, vec3 axis, float sine, float cosine) {
	return p*cosine + cross(axis,p)*sine + axis*dot(axis,p)*(1.-cosine);
}

void vertex() {
	skin = VERTEX;
	weights = pow(abs(NORMAL),vec3(3.));
	weights /= max(.001,dot(weights,vec3(1.)));
	if (part<=4) {
		// The cuff starts at the wrist. The elbow aims the rest of the fabric.
		vec3 z = vec3(0.,0.,1.);
		float t = VERTEX.z;
		float u = clamp((t-.018)/.088,0.,1.);
		float alpha = u*u*(3.-2.*u);
		vec3 tangent = normalize(mix(z,direction,alpha));
		vec3 axis = cross(z,tangent);
		float s = length(axis);
		axis /= max(.00001,s);
		vec3 radial = rotate_about(vec3(VERTEX.xy,0.),axis,s,tangent.z);
		NORMAL = rotate_about(NORMAL,axis,s,tangent.z);
		float along = .088*u*u*u*(1.-.5*u)+max(0.,t-.106)*(reach-.106)/.284;
		float curve = clamp((t-.062)/.328,0.,1.);
		float bend = sin(curve*PI);
		radial *= 1.+.16*bend;
		VERTEX = z*min(.062,t-.088*u*u*u*(1.-.5*u)) + direction*along + radial + elbow*bend;
	}
#ifdef WRITING_HALL
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
#else
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
#endif
}

vec3 relief(vec3 n, vec3 point, float height) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec3 a = cross(dy,n);
	vec3 b = cross(n,dx);
	float det = dot(dx,a);
	vec3 gradient = sign(det)*(dFdx(height)*a+dFdy(height)*b);
	// Limit the slope of a subpixel pore at grazing angles.
	vec3 tangent=gradient/max(abs(det),.000000001);
	return normalize(n-tangent*inversesqrt(1.+3.25*dot(tangent,tangent)));
}

vec3 grain(vec3 q) {
	return texture(fibers,q.xy).rgb*weights.z+
		texture(fibers,q.xz).rgb*weights.y+
		texture(fibers,q.yz).rgb*weights.x;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float rough = .88;
	if (part==5) {
		// Most of the lacquer is gone on the ridges, leaving dull wood
		// between thin patches of polished red and the two brass bands.
		vec3 tile = grain(skin*46.)-.5;
		vec3 broad = grain(skin*15.)-.5;
		vec3 along = normalize(vec3(.727,.647,.227));
		vec3 across = normalize(cross(along,vec3(0.,0.,1.)));
		vec2 radial = vec2(dot(skin,across),dot(skin,cross(across,along)));
		float phi = atan(radial.y,radial.x+1e-8);
		float peak = smoothstep(.47,.925,cos(phi*6.));
		float worn = smoothstep(.106,.215,UV.x);
		float endgrain = smoothstep(.995,.999,UV.x);
		float scuff = texture(dermis,vec2(dot(skin,along)*18.,radial.x*66.)).b;
		float score = smoothstep(.179,.487,.67*tile.b+.53*broad.r+.19*peak+scuff);
		float chip = max(scuff*.91,score);
		float paint = step(.098,UV.x);
		vec3 maple = vec3(.74,.496,.331);
		// Bare cedar and pigment interrupt the gold lines at the butt.
		float wear = worn*chip*(1.-endgrain);
		float along_edge=smoothstep(.0032,.00384,length(radial)+tile.r*.00031);
		ALBEDO = mix(base*vec3(.652,.85,.91)*(1.+.41*tile.b+.22*broad.b),maple,.94*wear);
		ALBEDO+=vec3(.101,.089,.078)*peak*worn;
		ALBEDO+=vec3(.056,.029,.03)*smoothstep(.7,.956,scuff)*worn;
		ALBEDO+=vec3(.055,.028,.016)*(1.-paint)*step(.039,UV.x);
		vec3 cross_section=mix(vec3(.395,.124,.087),vec3(.616,.354,.245),along_edge*.76);
		ALBEDO=mix(ALBEDO,cross_section*(1.+.54*tile.b+.47*broad.r),endgrain);
		NORMAL = relief(NORMAL,VERTEX,tile.r*.000073-.00016*wear);
		rough = mix(.368,.82,clamp(wear+.26*(1.-paint)+endgrain,0.,1.));
	} else {
		bool thread=UV.x<-.5;
		vec2 weave_uv=thread ? skin.xz*39. : UV;
		vec3 tex=texture(fibers,weave_uv*1.81).rgb-.5;
		vec3 tuft=texture(fibers,vec2(weave_uv.x-weave_uv.y,weave_uv.x+weave_uv.y)*1.92).rgb-.5;
		float weave=tex.g+.39*tuft.g+.19*tuft.b;
		// Seven repeats around the arm. The bias of the yarn in the
		// warm and dark bands is reversed. The outside edge is rubbed away.
		vec2 block=abs(fract(UV+vec2(.431,.316))-.5);
		float warp=smoothstep(.143,.156,block.x);
		float weft=smoothstep(.163,.174,block.y);
		float line=1.-smoothstep(.023,.042,min(abs(block.x-.326),abs(block.y-.327)));
		float stripe=1.-smoothstep(.009,.025,min(abs(block.x-.411),abs(block.y-.412)));
		float lock=1.-smoothstep(.011,.021,min(abs(block.x-.094),abs(block.y-.094)));
		vec3 ground=mix(vec3(.356,.413,.461),vec3(1.242,1.213,1.121),.51*(warp+weft));
		vec3 plaid=base*ground;
		plaid=mix(plaid,plaid*vec3(1.067,1.031,.937)+vec3(.059,.042,.012),.61*line);
		plaid+=base*vec3(.461,.397,.276)*stripe;
		plaid*=1.-.39*lock;
		float nap=clamp(weave*1.7+tex.b*.19+tuft.r*.29,-.29,.73);
		float edge=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),2.);
		vec3 wool=(part==2 || thread)?base:plaid;
		NORMAL=relief(NORMAL,VERTEX,weave*(thread?.000025:.00021));
		ALBEDO=wool*(1.+nap);
	}
#ifdef WRITING_HALL
	vec3 cloth = hall_linear(clamp(ALBEDO,vec3(0.),vec3(1.)));
	vec3 v = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 g = normalize(hall_normal);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	hall_base = cloth;
	hall_mirror = vec3(.04);
	hall_seen = hall_shade_surface(hall_position,g,n,v,cloth,rough,0.,1.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ALBEDO = vec3(0.);
	ROUGHNESS = rough;
#else
	vec3 cloth = room_linear(clamp(ALBEDO,vec3(0.),vec3(1.)));
	vec3 lamp = vec3(0.);
	if (beside>0.) {
		vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
		lamp = cloth*beside_light(room_position,n,n,INV_VIEW_MATRIX[0].xyz);
	}
	ROOM_SURFACE(cloth,rough,0.,1.,lamp)
#endif
}
#ifdef WRITING_HALL
#include "res://world/hall_torch.gdshaderinc"
#endif
