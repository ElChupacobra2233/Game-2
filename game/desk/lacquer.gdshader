shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://desk/resin_light.gdshaderinc"

uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool red = true;
uniform bool lead = false;
uniform bool computer = false;
uniform bool brown = false;
uniform bool bed = false;
uniform bool iron = false;
uniform bool rim = false;
uniform bool lamp = true;
uniform bool mains = true;
uniform vec3 pull = vec3(.0);
uniform mat4 hand_space;
uniform float clasp = 0.;
varying vec3 fingers;
varying vec3 p;
varying vec3 wt;
varying vec3 world;

void vertex(){
	p = VERTEX*4.85;
	// During the impossible lift the plug pulls only the free coils.
	// Wear coordinates remain attached to each turn of rubber.
	if (lead && red) {
		float turn = clamp((VERTEX.y-.026)/.05,0.,1.);
		VERTEX += pull*turn*turn*(3.-2.*turn);
	}
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	fingers = vec3(1.);
	if (clasp>0.) { fingers=(hand_space*vec4(world,1.)).xyz; }
	wt = pow(abs(NORMAL),vec3(6.));
	wt /= max(.001,dot(wt,vec3(1.)));
}

vec3 relief(vec3 n, vec3 point, float height) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec3 a = cross(dy,n);
	vec3 b = cross(n,dx);
	float det = dot(dx,a);
	vec3 gradient = sign(det)*(dFdx(height)*a+dFdy(height)*b);
	return normalize(max(abs(det),.000000001)*n-gradient);
}

float switch_shadow(vec2 point) {
	vec2 pitch = red ? vec2(.024,.023) : vec2(.034,.026);
	vec2 cell = round(point/pitch+vec2(.0,.5))-vec2(.0,.5);
	vec2 key = point - pitch*clamp(cell,vec2(-1.,-1.5),vec2(1.,1.5));
	vec2 extent = red ? vec2(.0097,.00945) : vec2(.01495,.01148);
	vec2 offset = key+vec2(.00104,-.00093);
	vec2 inner = abs(offset)-extent+vec2(.00132);
	float d = length(max(inner,vec2(.0)))+min(max(inner.x,inner.y),.0)-.00132;
	return .639+.361*smoothstep(-.001,.0042,d);
}

// The reflected window and work light fade where the pads touch the handle.
// Distances in local hand space prevent a transported shadow on the cradle.
float coverage(vec3 point) {
	vec4 x = vec4(-.0263,-.0075,.0095,.0232);
	vec4 z = vec4(-.0081,-.0022,-.0064,-.0124);
	vec4 dx = point.x-x;
	vec4 dz = max(vec4(.0),point.z-z);
	vec4 gap = sqrt(dx*dx+dz*dz);
	float finger = min(min(gap.x,gap.y),min(gap.z,gap.w));
	float thumb = max(.0,length(point.xz-vec2(-.023,.007))-.0035);
	float proximity = 1.-smoothstep(.003,.018,min(thumb,finger));
	float web = 1.-smoothstep(.023,.053,abs(point.x));
	float behind = smoothstep(-.012,.012,point.y);
	float fade = 1.-smoothstep(.026,.046,length(point.yz));
	return mix(max(.588*proximity,.284*web),.687*web,behind)*fade;
}

void fragment(){
	vec4 finish = texture(wear,p.xy)*wt.z+texture(wear,p.xz)*wt.y+texture(wear,p.zy)*wt.x;
	float foot = 1.-smoothstep(.765,.806,world.y);
	float curve = COLOR.g;
	float recess = 1.-COLOR.b;
	float contact = COLOR.r;
	if (bed) { contact *= switch_shadow(UV); }
	// The broad faces show hand oils and long cuts. Primer loss follows
	// outer edges. The darker, recessed seams retain a film of dirt.
	float rub_height = 1.-smoothstep(.769,.781,world.y);
	float chilled = red?.137:.024;
	float exposure = finish.r+.114*curve+(red?.082:.043)*foot+chilled*rub_height;
	float chips = smoothstep(.517,.643,exposure);
	float rub = smoothstep(.394,.597,exposure);
	float damage = lead?.0:min(1.,.89*chips+.197*rub);
	float stain = smoothstep(.458,.639,finish.r+.117*recess);
	vec3 coat = red?vec3(.518,.096,.071):vec3(.72,.61,.48);
	vec3 dust = red?vec3(.682,.546,.35):vec3(.217,.144,.082);
	if (computer) { coat = brown?vec3(.377,.309,.212):vec3(.557,.471,.351); }
	if (lead) { coat = red?vec3(.491,.088,.062):vec3(.672,.531,.37); }
	if (iron) {
		coat = rim?vec3(.373,.325,.252):vec3(.271,.264,.247);
		dust = vec3(.603,.479,.306);
	}
	coat *= .347+.936*finish.g+.059*curve;
	if (!lead) {
		// A narrow rust-coloured lip remains between missing primer and
		// the intact enamel. It follows the actual edges of each scar.
		coat *= vec3(1.)-vec3(.211,.322,.415)*max(.0,rub-chips);
	}
	coat *= vec3(1.)-vec3(.18,.265,.374)*(recess*.32+stain*.743);
	contact = min(1.,contact*.859+.141);
	float shade = .0;
	if (clasp>0. && dot(fingers,fingers)<.005) {
		shade = clasp*coverage(fingers);
		contact *= 1.-shade;
	}
	ALBEDO = mix(coat,dust,damage)*contact;
	float base = lead?.157:(red?.109:.181);
	if (computer) { base = brown?.359:.265; }
	if (iron) { base = rim?.141:.235; }
	float cradle = (1.-smoothstep(.068,.118,abs(world.x-.316)))*(1.-smoothstep(.32,.379,world.z));
	cradle *= (1.-smoothstep(.858,.87,world.y))*float(!lead);
	float rough = base+.204*finish.b+.269*damage+.083*recess-.03*curve;
	ROUGHNESS = clamp(rough+.33*cradle,.091,.95);
	SPECULAR = lead?.568:(.51-.44*cradle)*(1.-shade);
	METALLIC = iron?(rim?.52:.243):.0;
	vec3 normal = relief(NORMAL,VERTEX,(finish.a-.5)*(lead?.000024:.000179));
	NORMAL = normal;
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normal);
	float gloss = 1.-smoothstep(.19,.59,rough);
	vec3 highlights = reflected_station(world,ray,dot(VIEW,normal),gloss,lamp,mains);
	float strength = computer?.31:(iron?.621:(lead?.767:.953));
	vec3 return_light = ALBEDO*station_bounce(lamp,mains)*(computer?.497:((red||iron)?1.07:.625));
	if (red && !lead && !bed && lamp) {
		// A low, dark-red return from the varnish separates the bottom
		// casting from the table edge, including its exposed undercoat.
		float kick = 1.-smoothstep(.788,.831,world.y);
		return_light += ALBEDO*vec3(.267,.172,.118)*kick;
	}
	if (iron) {
		vec3 to_key = normalize(vec3(.29,1.103,.3)-world);
		// Upturned sheet metal sees the panes and a narrow strip of the
		// fluorescent. The drawn front returns the light from the oak.
		float upward = clamp((INV_VIEW_MATRIX*vec4(normal,.0)).y,.0,1.);
		vec3 sky = vec3(.031,.058,.091)*upward*(.45+.55*float(mains));
		vec3 table = vec3(.072,.042,.028)*(.25+.75*float(lamp))*(1.-upward);
		return_light += (sky+table)*contact*mix(.65,1.,finish.g);
		return_light += coat*vec3(.248,.176,.112)*contact*max(.0,dot(to_key,ray))*float(lamp);
	}
	EMISSION = return_light + strength*highlights*(1.-.885*damage)*contact*(1.-.858*cradle);
}
