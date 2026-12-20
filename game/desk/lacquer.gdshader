shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://desk/resin_light.gdshaderinc"
#include "res://desk/tap_shade.gdshaderinc"

uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D polish : filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec2 pitch = red ? vec2(.024,.0242) : vec2(.034,.026);
	vec2 cell = round(point/pitch+vec2(.0,.5))-vec2(.0,.5);
	vec2 key = point - pitch*clamp(cell,vec2(-1.,-1.5),vec2(1.,1.5));
	vec2 extent = red ? vec2(.0097,.00945) : vec2(.01495,.01148);
	vec2 offset = key+vec2(.00104,-.00093);
	vec2 inner = abs(offset)-extent+vec2(.00132);
	float d = length(max(inner,vec2(.0)))+min(max(inner.x,inner.y),.0)-.00132;
	if (red) { return .326+.674*smoothstep(-.00053,.0053,d); }
	return .597+.403*smoothstep(-.001,.0042,d);
}

// The reflected window and work light fade where the pads touch the handle.
// Distances in local hand space prevent a transported shadow on the cradle.
float coverage(vec3 point) {
	vec4 x = vec4(-.0271,-.0076,.0082,.0229);
	vec4 z = vec4(-.0108,-.0034,-.0071,-.0135);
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
	bool enamel = !(iron || computer || lead);
	bool grip = enamel && UV.y>.99;
	float worn = grip ? UV.x : .0;
	// A cloth runs obliquely across the receiver, so short threads can
	// continue from the bezel over its rounded edge. Sample in local
	// coordinates. The film rides with the telephone during pickup.
	vec2 cloth = vec2(p.x+.569*p.y,p.z-.611*p.y)*1.1085;
	vec4 marks = enamel ? texture(polish,cloth) : vec4(.0,.0,.4,.55);
	// Only fixed castings develop the chipped band where they meet
	// the desk. Lowering a receiver cannot age its mouthpiece.
	float foot = grip?.0:1.-smoothstep(.765,.806,world.y);
	float curve = COLOR.g;
	if (bed) {
		// The broad cap is triangulated from the return. Interpolating
		// the bevel from its outside vertices alone would polish the
		// whole plate, even at the centre of a protected key well.
		vec2 span = red ? vec2(.066,.0665) : vec2(.0625,.0615);
		vec2 point = UV+vec2(.0,red?.0115:.013);
		float arc = length(max(vec2(.0),abs(point)-span))-(red?.008:.006);
		curve = mix(.138,curve,smoothstep(-.0036,-.00061,arc));
	}
	float recess = 1.-COLOR.b;
	float contact = COLOR.r;
	float collar = grip ? smoothstep(.059,.143,-p.y) : .0;
	contact *= 1.-.15*collar;
	float well = bed ? switch_shadow(UV) : 1.;
	contact *= well;
	// The broad faces show hand oils and long cuts. Primer loss follows
	// outer edges. The darker, recessed seams retain a film of dirt.
	float rub_height = grip?.0:1.-smoothstep(.769,.781,world.y);
	float chilled = red?.137:.024;
	float shoe = red && enamel ? .014*foot+.009*rub_height : .0;
	float exposure = finish.r+.114*curve+(red?.082:.043)*foot+chilled*rub_height;
	if (enamel) {
		// Frequent handling burnishes the grip. Oxide appears first
		// on the exposed lower casting and along the return of a rim.
		exposure += shoe+.062*curve+marks.g*.142-.104*worn-(red?.039:.0);
	}
	float chips = smoothstep(.517,.643,exposure);
	float rub = smoothstep(.394,.597,exposure);
	float damage = lead?.0:min(1.,.89*chips+.197*rub);
	float stain = smoothstep(.458,.639,finish.r+.117*recess);
	vec3 coat = red?vec3(.461,.143,.094):vec3(.72,.61,.48);
	vec3 dust = red?vec3(.548,.426,.302):vec3(.247,.172,.112);
	if (computer) { coat = brown?vec3(.377,.309,.212):vec3(.557,.471,.351); }
	if (lead) { coat = red?vec3(.473,.104,.083):vec3(.672,.531,.37); }
	if (iron) {
		coat = rim?vec3(.391,.329,.222):vec3(.259,.237,.213);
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
	vec3 up = mat3(INV_VIEW_MATRIX)*NORMAL;
	float recess_film = 1.+recess*.47+(1.-well)*2.7;
	float collect = .53+.37*curve+.17*foot;
	// Dust settled while the phone was on its hook. Pick up the
	// grain and the dust together when the player turns away.
	float shelf = grip ? dot(up,normalize(MODEL_MATRIX[1].xyz)) : up.y;
	float lint = marks.r*(.303+.377*max(.0,shelf))*recess_film*collect*(1.-.73*worn);
	float film = clamp(lint*(red?1.29:.907),.0,.649);
	vec3 residue = red?vec3(.758,.637,.478):vec3(.224,.147,.071);
	vec3 colour = mix(coat,dust,damage);
	if (enamel) {
		// Fine cuts break the lacquer; the deepest reveal their pale lip.
		colour = mix(colour,residue,clamp(film+.171*marks.g,.0,.739));
	}
	ALBEDO = colour*contact;
	float base = lead?.157:(red?.144:.181);
	if (computer) { base = brown?.359:.265; }
	if (iron) { base = rim?.178:.263; }
	float cradle = (1.-smoothstep(.068,.118,abs(world.x-.316)))*(1.-smoothstep(.32,.379,world.z));
	cradle *= (1.-smoothstep(.858,.87,world.y))*float(red && !lead);
	float rough = base+.204*finish.b+.269*damage+.083*recess-.03*curve;
	if (enamel) { rough += .235*film+.11*marks.g-.027*worn+.20*(marks.b-.375); }
	ROUGHNESS = clamp(rough+.33*cradle,.091,.95);
	SPECULAR = lead?.568:mix((red?.421:.51),.07,cradle)*(1.-shade);
	METALLIC = iron?(rim?.52:.243):.0;
	float height = (finish.a-.5)*(lead?.000024:.000179);
	if (enamel) { height += (marks.a-.55)*(.000157-.000036*worn); }
	vec3 normal = relief(NORMAL,VERTEX,height);
	NORMAL = normal;
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normal);
	float gloss = 1.-smoothstep(.19,.59,rough);
	vec3 highlights = reflected_station(world,ray,dot(VIEW,normal),gloss,lamp,mains);
	float strength = computer?.31:(iron?.621:(lead?.767:.953));
	vec3 return_light = ALBEDO*station_bounce(lamp,mains)*(computer?.497:((red||iron)?1.07:.625));
	if (red && !lead && !bed && lamp) {
		// A low, dark-red return from the varnish separates the bottom
		// casting from the table edge, including its exposed undercoat.
		float kick = smoothstep(.721,.775,world.y)*(1.-smoothstep(.788,.831,world.y));
		kick *= 1.-smoothstep(.53,.676,abs(world.z));
		return_light += ALBEDO*vec3(.267,.172,.118)*kick;
	}
	if (iron) {
		vec3 to_key = normalize(vec3(.29,1.103,.3)-world);
		// Upturned sheet metal sees the panes and a narrow strip of the
		// fluorescent. The drawn front returns the light from the oak.
		float upward = clamp((INV_VIEW_MATRIX*vec4(normal,.0)).y,.0,1.);
		vec3 sky = vec3(.026,.042,.058)*upward*(.45+.55*float(mains));
		vec3 table = vec3(.089,.052,.028)*(.12+.88*float(lamp))*(1.-upward);
		return_light += (sky+table)*contact*mix(.65,1.,finish.g);
		// Touch-polished returns catch the same task lamp as the enamel.
		// Leave recessed slots dark and keep sharp trim in the rain light.
		float roll = smoothstep(.06,.44,max(abs(up.x),abs(up.y)));
		float burnish = (rim?.24:.113)+curve*(.138+.41*roll);
		float catch_light = max(.0,dot(to_key,ray));
		float face = max(.0,dot(up,to_key));
		vec3 warmth = vec3(.267,.163,.092)*burnish*(.41*face+.59*catch_light);
		highlights *= mix(vec3(1.),vec3(1.,.888,.729),float(lamp));
		return_light += warmth*contact*(1.-damage*.58)*float(lamp);
	}
	if (enamel) {
		// Both slivers are responses to the station, neither is a
		// permanent painted stripe. The crease goes dark under a hand.
		vec3 lamp_dir = normalize(vec3(.485,1.1032,-.149)-world);
		float direct = max(.0,dot(ray,lamp_dir));
		float edge = pow(max(.0,1.-dot(VIEW,normal)),2.);
		float hot = smoothstep(.61,.997,direct);
		float bright = float(lamp);
		vec3 bronze = vec3(1.,.714,.433)*bright;
		vec3 cool = vec3(.026,.048,.061)*float(mains);
		float grazing = pow(max(.0,1.-dot(VIEW,normal)),.73);
		float to_lamp = max(.0,dot(up,lamp_dir));
		vec3 rim_light = (bronze*(.036+.158*hot)*(.37+.63*to_lamp)+cool*grazing)*curve;
		rim_light += bronze*(.311*hot+.059)*edge;
		rim_light += bronze*(.115*film+.041*marks.g)*(.51+hot);
		// A protected gap is dark even when the end cap is polished.
		float joint = smoothstep(.0,.67,recess);
		float protected_area = max(joint,.89*(1.-well));
		return_light += rim_light*contact*(1.-damage*.707)*(1.-.754*shade);
		highlights *= 1.-.59*protected_area;
		if (red) {
			// Warm reflected oak below the handle. Leave the cooler
			// window reflection along the top of the shell.
			float down = 1.-smoothstep(.054,.58,up.y);
			float rim_hit = pow(max(.0,dot(ray,normalize(vec3(.486,1.122,-.101)-world))),26.);
			highlights *= vec3(.913,.817,.701);
			highlights += bronze*(.151*rim_hit+.065*down*edge);
			return_light += ALBEDO*vec3(.019,.039,.015)*bright;
			// The rolled thread line shades the outside of each cap.
			float shoulder = grip ? smoothstep(.11,.17,abs(p.x)+abs(p.z)) : .0;
			float falloff = shoulder*(1.-worn)*(1.-collar);
			vec3 ceiling = normalize(vec3(.62,2.68,.65)-world);
			float sweep = pow(max(.0,dot(ray,ceiling)),78.);
			highlights += vec3(.23,.211,.176)*float(mains)*sweep*falloff;
		}
	}
	EMISSION = return_light + strength*highlights*(1.-.885*damage)*contact*(1.-.858*cradle);
	float stroke=tap_shade(world);
	ALBEDO*=stroke;
	EMISSION*=stroke;
}
