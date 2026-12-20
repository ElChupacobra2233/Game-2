shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;

#include "res://desk/pores.gdshaderinc"
uniform sampler2D fibers : filter_linear_mipmap,repeat_enable;
uniform sampler2D knuckle : filter_linear_mipmap,repeat_disable;
uniform sampler2D marbling : filter_linear_mipmap,repeat_enable;
uniform sampler2D dermis : filter_linear_mipmap,repeat_enable;
uniform bool lamp = false;
uniform bool ceiling = false;
uniform float roll = -2.793;
uniform float casting = 1.;
uniform int part = 0;
uniform float looseness = 0.;
uniform float pressure = 0.;
uniform bool knocking = false;
uniform mat3 hem = mat3(1.);
uniform vec3 joint = vec3(.029,.033,.069);
varying vec3 skin;
varying vec3 world;
varying vec3 weights;
varying float contact;

vec3 rotate_about(vec3 p, vec3 axis, float sine, float cosine) {
	return p*cosine + cross(axis,p)*sine + axis*dot(axis,p)*(1.-cosine);
}

void vertex() {
	skin = VERTEX;
	contact = 0.;
	vec3 norm = abs(NORMAL);
	weights = pow(norm,vec3(3.));
	weights /= max(.001,dot(weights,vec3(1.)));
	float wrist = smoothstep(.026,.086,skin.z);
	VERTEX.x += wrist*.031;
	VERTEX.z -= wrist*.009;
	NORMAL = rotate_about(NORMAL,vec3(0.,1.,0.),.36*wrist,sqrt(1.-.1296*wrist*wrist));
	// Outside the cradle, the four fingertips close toward the palm and
	// the thumb pivots forward to rest across the first two digits.
	if (knocking) {
		float thumb = smoothstep(.001,.016,skin.z);
		float fold = 1.-smoothstep(-.023,.013,skin.y);
		float curl = fold*smoothstep(-.036,-.011,skin.z);
		VERTEX += vec3(.007*thumb*fold,curl*(.017-.010*thumb),curl*(.011-.036*thumb));
	}
	// Tighten the distal pads around the grip. The nails follow the same skin.
	float pad = (1.-smoothstep(-.025,.001,skin.y))*pressure;
	float thumb_pad = smoothstep(.003,.017,skin.z);
	VERTEX.y += .00084*pad;
	VERTEX.z += pad*mix(.00154,-.00141,thumb_pad);
	VERTEX.x += pad*.00068*thumb_pad;
	if (!knocking) {
		// As the receiver turns toward the ear, each distal phalanx
		// hinges about its own joint. The short finger hooks furthest.
		float turn = smoothstep(1.56,2.66,-roll);
		float mid = smoothstep(-.0215,-.0135,skin.x);
		float ring = smoothstep(-.0025,.0045,skin.x);
		float little = smoothstep(.014,.021,skin.x);
		float tip = smoothstep(.005,.022,-skin.y)*(1.-smoothstep(.003,.007,skin.z));
		float hook = -.103-.093*mid-.073*ring-.105*little;
		float curled = smoothstep(.002,.016,-skin.y)*(1.-smoothstep(.003,.007,skin.z));
		VERTEX.x += curled*turn*(-.00021*ring-.00289*little+.00147*(1.-mid));
		vec3 pivot = vec3(.0,-.01137-.00227*mid+.00068*ring+.00493*little,
			-.03065+.00013*mid+.00053*ring+.00108*little);
		float bend = hook*tip*turn*(.94+.26*pressure);
		VERTEX = pivot+rotate_about(VERTEX-pivot,vec3(1.,0.,0.),sin(bend),cos(bend));
		NORMAL = rotate_about(NORMAL,vec3(1.,0.,0.),sin(bend),cos(bend));
		// The opposing thumb settles onto the outside of the index as
		// the two load-bearing fingers take over from the little one.
		float thumb = (1.-smoothstep(-.019,.011,skin.y))*smoothstep(.002,.006,skin.z) *
			(1.-smoothstep(-.011,.007,skin.x))*turn;
		VERTEX += vec3(-.0052,-.00193,-.01045)*thumb;
		// Project the soft pads onto the actual moving receiver mould.
		// The cross-section matches telephone.py's hard casting.
		float angle = sin(roll);
		float cosine = cos(roll);
		vec3 grip = rotate_about(VERTEX,vec3(1.,0.,0.),angle,cosine);
		float from_center = abs(grip.x)/casting;
		float taper = smoothstep(.018,.091,from_center);
		float arch = (-.030*pow(from_center/.116,2.)-.012*taper*taper)*casting;
		vec2 radius = vec2(.016+.0041*taper,.022+.009*taper)*casting;
		vec2 delta = grip.yz-vec2(arch,.0);
		vec2 profile = pow(abs(delta/radius),vec2(3.1));
		float depth = pow(max(profile.x+profile.y,.001),1./3.1);
		float tight = (1.-smoothstep(.047,.065,from_center)) *
			(1.-smoothstep(1.003,1.49,depth*casting))*(1.-smoothstep(.0,.34,looseness));
		// The bent pads lose reflected oak and overhead fill along the
		// cradle. Preserve the edge of each nail facing the desk lamp.
		contact = tight*(1.-smoothstep(1.01,1.53,depth*casting));
		grip.yz += delta*(1.001/depth-1.)*tight;
		VERTEX = rotate_about(grip,vec3(1.,0.,0.),-angle,cosine);
	}
	if (looseness>.0) {
		// Open the four curling digits on approach, then oppose with the thumb.
		vec3 pivot = vec3(0.,.024,-.008);
		vec3 p = VERTEX-pivot;
		float roots = smoothstep(-.006,.015,skin.y);
		float free = 1.-smoothstep(.001-.008*roots,.006+.012*roots,skin.z);
		// The first two fingers guide the receiver. The ring and little
		// finger curl a fraction earlier, the thumb closes last.
		float index = 1.-smoothstep(-.029,.026,skin.x);
		float delay = looseness*(1.-looseness);
		float travel = looseness+mix(-.43,.23,index)*delay;
		float turn = travel*1.35*smoothstep(.009,.047,length(p.yz))*free;
		VERTEX = pivot + rotate_about(p,vec3(1.,0.,0.),sin(turn),cos(turn));
		NORMAL = rotate_about(NORMAL,vec3(1.,0.,0.),sin(turn),cos(turn));
		float thumb = smoothstep(.002,.007+.02*roots,skin.z) *
			(1.-smoothstep(-.001,.029,skin.y))*(1.-smoothstep(-.011,.011,skin.x));
		VERTEX += (looseness+.49*delay)*thumb*vec3(-.019,.019,.016);
	}
	// The hand follows the phone. Its hidden forearm follows the turning
	// shirt instead. Seat the last few millimetres under the inside fold.
	if (skin.z>.033) {
		float flex = smoothstep(.044,.079,skin.z);
		vec3 local = transpose(hem)*(VERTEX-joint);
		local = mix(local,skin-vec3(.001,.033,.078),flex);
		float entering = smoothstep(-.012,.001,local.z);
		vec2 lining = mix(vec2(.027,.019),vec2(.021,.014),smoothstep(.002,.023,local.z));
		float outside = max(0.,length(local.xy/lining)-1.);
		local.xy /= 1.+outside*entering*smoothstep(.033,.046,skin.z);
		VERTEX = joint+hem*local;
		NORMAL = normalize(mix(NORMAL,hem*NORMAL,flex));
	}
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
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

// Microscopic marks are attached to the skin. Triplanar coverage lets
// them track the hand through the roll of the wrist and over each knuckle.
vec3 pores_and_hair(vec3 q) {
	return texture(dermis,q.xy).rgb*weights.z+
		texture(dermis,q.xz).rgb*weights.y+
		texture(dermis,q.zy).rgb*weights.x;
}

vec3 skin_furrows(vec3 q) {
	return texture(marbling,q.xy).rgb*weights.z+
		texture(marbling,q.xz).rgb*weights.y+
		texture(marbling,q.zy).rgb*weights.x;
}

vec3 grain(vec3 q) {
	return texture(fibers,q.xy).rgb*weights.z+
		texture(fibers,q.xz).rgb*weights.y+
		texture(fibers,q.yz).rgb*weights.x;
}

void fragment() {
	vec3 base = COLOR.rgb;
	vec4 micro=dermal_relief(skin,weights);
	vec3 slope = mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*micro.xyz*(part==1?.062:.417);
	NORMAL = dry_normal(NORMAL,slope);
	vec3 tile = vec3(micro.w);
	vec3 broad = grain(skin*11.)-.5;
	vec3 dermal = pores_and_hair(skin*15.6);
	vec3 oil = skin_furrows(skin*16.12)-.5;
	float dry = part==0?1.:.09;
	float pores = tile.r;
	float hair = smoothstep(.008,.068,skin.z)*smoothstep(.018,.035,skin.y) * dermal.g;
	float line = dermal.r;
	float ridges = sin(43.*UV.x+.69*UV.y);
	float crest = smoothstep(.79,.91,UV.y)*(1.-smoothstep(.94,1.,abs(UV.x)));
	vec3 tint = vec3(.893,.983,1.035);
	vec3 detail = tile.b*vec3(.015,.011,.010)+vec3(.018*pores);
	// Finer and cooler on the high points. The skin hollows remain
	// warm from the paper. A separate layer runs along each nail bed.
	float warm = broad.b*.13-broad.r*.07;
	detail += vec3(.038,.032,.029)*oil.r + vec3(.024,.017,.012)*oil.g + vec3(.039,.036,.032)*broad.b + vec3(.011,-.065,-.09)*warm;
	float height = (.000015*pores+.000027*broad.r+.000082*hair-.000064*line+.000086*oil.r)*dry;
	if (part==1) { height+=ridges*.000009; }
	// Shallow, folded skin around each joint. The creases follow the
	// original finger pads through the grip and along the striking hand.
	float forward = 1.-smoothstep(-.029,-.018,skin.z);
	vec3 fold = (texture(knuckle,skin.xy/.08+.5).rgb-.5)*dry*forward;
	height += .000368*fold.r;
	NORMAL = relief(NORMAL,VERTEX,height);
	float blanch = (1.-smoothstep(-.021,.003,skin.y))*pressure;
	ALBEDO = base*tint*.887+detail*(.32+.68*dry)+blanch*vec3(.023,.035,.026);
	ALBEDO *= 1. - dry*(.302*hair+.123*line)+.249*fold.r;
	ALBEDO += vec3(.064,.021,.002)*fold.g;
	// Thumb pad and creases stay warm. The outer edges carry cool spill.
	float hollow = smoothstep(.003,.022,skin.y)*smoothstep(-.028,-.015,skin.z);
	float reflected = 1.-smoothstep(.015,.039,length(skin.yz));
	ALBEDO *= vec3(1.069,1.038,1.049)*(1.-.173*hollow-.26*reflected);
	ALBEDO += vec3(.017,.022,.027)*dry*forward;
	if (part==1) {
		ALBEDO = mix(ALBEDO,vec3(.864,.763,.656),.34*crest) + ridges*.008;
		float side = smoothstep(.44,.987,abs(UV.x));
		float bed = (1.-smoothstep(.0,.39,UV.y))*(1.-side);
		float cuticle = 1.-smoothstep(.013,.084,abs(UV.y-.031-.119*UV.x*UV.x));
		ALBEDO *= 1.-.113*side-.103*cuticle;
		ALBEDO += vec3(.063,.061,.059)*(1.-side);
		ALBEDO += vec3(.047,.034,.031)*bed;
		ALBEDO *= vec3(.946,.962,.996);
		// The rim of the nail turns white only beyond the nail bed.
		ALBEDO += vec3(.017,.029,.026)*smoothstep(.23,.72,UV.y)*(1.-side);
	}
	float covered = contact*dry;
	ALBEDO *= 1.-vec3(.24,.293,.31)*covered;
	float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	EMISSION = ALBEDO*vec3(.094,.088,.083)*(1.+.48*edge);
	if (lamp || ceiling) {
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		vec3 source = vec3(.485,1.1032,-.149)-world;
		vec3 light = normalize(source);
		float pool = lamp ? 1.-smoothstep(.54,1.67,length(source)) : 0.;
		float gloss = max(.0,dot(ray,light));
		float surface = max(.0,dot(mat3(INV_VIEW_MATRIX)*NORMAL,light));
		vec3 bounce = normalize(vec3(.43,.83,.47));
		float bounce_spec = max(.0,dot(ray,bounce));
		// A cool rim of overhead spill breaks along the top knuckles.
		vec3 fill = normalize(vec3(-.47,.898,-.53));
		float glint = pow(max(.0,dot(ray,fill)),15.);
		if (ceiling) { EMISSION += vec3(.052,.068,.089)*glint*(.89+pores); }
		float grain_mask = clamp(.89+1.12*oil.b+.37*broad.r-line*.81,.06,1.67);
		float sheen = (.03*pow(bounce_spec,25.)+.092*pow(bounce_spec,51.))*grain_mask;
		float span = dot(ray,normalize(vec3(.58,.715,.21)));
		float catchlight = pow(max(.0,span),4.);
		sheen += .031*catchlight*grain_mask*max(0.,1.+oil.r*2.1+pores*1.1);
		EMISSION += vec3(1.,.864,.734)*sheen*pool;
		EMISSION += pool*vec3(1.,.788,.625)*((.113*pow(gloss,20.)+.228*pow(gloss,78.))*grain_mask+.037*surface);
		EMISSION += ALBEDO*vec3(.143,.096,.087)*pool;
	}
	EMISSION *= 1.-.54*covered;
	SPECULAR = (part==0?.367:.382)*(1.-.56*covered);
	ROUGHNESS = part==0?.493+.105*pores+.058*line-.109*oil.b-.038*fold.b:.368+.041*pores;
}
