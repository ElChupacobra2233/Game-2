shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;

uniform sampler2D fibers : filter_linear_mipmap,repeat_enable;
uniform sampler2D dermis : filter_linear_mipmap,repeat_enable;
uniform int part = 0;
uniform bool lit = true;
uniform float pressure = 0.;
uniform vec3 direction = vec3(0.,0.,1.);
uniform float reach = .39;
uniform vec3 elbow = vec3(0.);
varying vec3 skin;
varying vec3 weights;
varying vec3 world;

vec3 rotate_about(vec3 p, vec3 axis, float sine, float cosine) {
	return p*cosine + cross(axis,p)*sine + axis*dot(axis,p)*(1.-cosine);
}

void vertex() {
	skin = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	weights = pow(abs(NORMAL),vec3(3.));
	weights /= max(.001,dot(weights,vec3(1.)));
	if (part<=1) {
		float squeeze = 1.-smoothstep(.032,.061,skin.x);
		vec3 barrel = normalize(vec3(.668,.716,.201));
		vec3 radial = VERTEX - barrel*dot(VERTEX,barrel);
		VERTEX -= radial*.032*squeeze*pressure;
	} else if (part<=4) {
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

vec3 grain(vec3 q) {
	return texture(fibers,q.xy).rgb*weights.z+
		texture(fibers,q.xz).rgb*weights.y+
		texture(fibers,q.yz).rgb*weights.x;
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (part<=1) {
		vec3 tile = grain(skin*37.)-.5;
		vec3 broad = grain(skin*11.)-.5;
		vec3 dermal = pores_and_hair(skin*15.6);
		float dry = part==0?1.:.09;
		float pores = tile.r;
		float hair = smoothstep(.051,.132,skin.x) * dermal.g;
		float line = dermal.r;
		float ridges = sin(43.*UV.x+.69*UV.y);
		float crest = smoothstep(.79,.91,UV.y)*(1.-smoothstep(.94,1.,abs(UV.x)));
		vec3 tint = vec3(.951,1.004,1.077);
		vec3 detail = tile.b*vec3(.051,.049,.048)+vec3(.031*pores);
		// Finer and cooler on the high points. The skin hollows remain
		// warm from the paper. A separate layer runs along each nail bed.
		float warm = broad.b*.13-broad.r*.07;
		detail += vec3(.069,.047,.041)*broad.b + vec3(.011,-.065,-.09)*warm;
		float height = (.000122*pores+.000081*broad.r+.000134*hair-.000212*line)*dry;
		if (part==1) { height+=ridges*.000017; }
		NORMAL = relief(NORMAL,VERTEX,height);
		float blanch = (1.-smoothstep(.032,.062,skin.x))*pressure;
		ALBEDO = base*tint*.898+detail*(.32+.68*dry)+blanch*vec3(.023,.035,.026);
		ALBEDO *= 1. - dry*(.531*hair+.251*line);
		if (part==1) {
			ALBEDO = mix(ALBEDO,vec3(.857,.701,.575),.34*crest) + ridges*.008;
			ALBEDO += vec3(.039,.027,.016)*(1.-smoothstep(.63,1.,abs(UV.x)));
		}
		float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		EMISSION = ALBEDO*vec3(.101,.086,.072)*(1.+.48*edge);
		if (lit) {
			vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
			vec3 light = normalize(vec3(.485,1.1032,-.149)-world);
			float gloss = max(.0,dot(ray,light));
			float surface = max(.0,dot(mat3(INV_VIEW_MATRIX)*NORMAL,light));
			vec3 bounce = normalize(vec3(.43,.83,.47));
			float bounce_spec = max(.0,dot(ray,bounce));
			// A cool rim of overhead spill breaks along the top knuckles.
			vec3 fill = normalize(vec3(-.47,.898,-.53));
			float glint = pow(max(.0,dot(ray,fill)),15.);
			EMISSION += vec3(.071,.071,.078)*glint*(.89+pores);
			float grain_mask = clamp(.9+.66*pores+.53*broad.r-line*1.3,.1,1.45);
			float oil = (.077*pow(bounce_spec,22.)+.104*pow(bounce_spec,72.))*grain_mask;
			EMISSION += vec3(1.,.864,.734)*oil;
			EMISSION += vec3(1.,.788,.625)*((.113*pow(gloss,20.)+.228*pow(gloss,78.))*grain_mask+.048*surface);
			EMISSION += ALBEDO*vec3(.127,.097,.094);
		}
		SPECULAR = part==0?.367:.382;
		ROUGHNESS = part==0?.501+.25*pores+.095*line:.418+.061*pores;
	} else if (part==5) {
		// Most of the lacquer is gone on the ridges, leaving dull wood
		// between thin patches of polished red and the two brass bands.
		vec3 tile = grain(skin*46.)-.5;
		vec3 broad = grain(skin*15.)-.5;
		vec3 along = normalize(vec3(.668,.716,.201));
		vec3 across = normalize(cross(along,vec3(0.,0.,1.)));
		vec2 radial = vec2(dot(skin,across),dot(skin,cross(across,along)));
		float phi = atan(radial.y,radial.x+1e-8);
		float peak = smoothstep(.37,.98,cos(phi*6.));
		float worn = smoothstep(.106,.215,UV.x);
		float endgrain = smoothstep(.994,.999,UV.x);
		float scuff = texture(dermis,vec2(dot(skin,along)*18.,radial.x*66.)).b;
		float score = smoothstep(.179,.487,.67*tile.b+.53*broad.r+.19*peak+scuff);
		float chip = max(scuff*.91,score);
		float paint = step(.098,UV.x);
		vec3 maple = vec3(.74,.496,.331);
		float wear = worn*chip;
		ALBEDO = mix(base*vec3(.808,.921,1.099)*(1.+.41*tile.b+.22*broad.b),maple,.795*wear);
		ALBEDO *= 1.-.335*endgrain;
		ALBEDO += vec3(.082,.061,.048)*peak*worn;
		NORMAL = relief(NORMAL,VERTEX,tile.r*.000073-.00016*wear);
		ROUGHNESS = mix(.341,.82,clamp(wear+.26*(1.-paint)+endgrain,0.,1.));
		float gloss_cosine = max(.0,dot(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL),normalize(vec3(.43,.83,.47))));
		float clearcoat = (.132*pow(gloss_cosine,14.)+.22*pow(gloss_cosine,66.))*(1.-wear)*(1.-endgrain);
		EMISSION = lit?ALBEDO*.182 + vec3(1.,.823,.714)*clearcoat:vec3(0.);
		SPECULAR = .39-.25*endgrain;
	} else {
		vec3 tex = texture(fibers,UV).rgb-.5;
		float weave = part==2 ? tex.b : tex.g;
		if (part==2) { base = vec3(.293,.274,.195); }
		vec2 block = abs(fract(UV*vec2(.71,.56))-.5);
		float check = smoothstep(.09,.13,block.x)+smoothstep(.09,.13,block.y);
		float stripe = 1.-smoothstep(.022,.043,min(abs(block.x-.32),abs(block.y-.32)));
		vec3 wool = base*(.39+.52*check)+vec3(.093,.067,.023)*stripe;
		NORMAL = relief(NORMAL,VERTEX,weave*(part==2?.00008:.00038));
		ALBEDO = (part>=3?wool*vec3(1.17,1.04,.90):base)*(1.+.77*weave+.24*tex.r);
		EMISSION = base*(lit?.161:.067);
		if (lit) {
			float facing = max(.0,dot(mat3(INV_VIEW_MATRIX)*NORMAL,normalize(vec3(.46,.37,-.43))));
			float rim = pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),2.);
			EMISSION += vec3(.131,.095,.056)*(facing+.5*rim)*(.68+.62*weave);
		}
		ROUGHNESS = .88;
		SPECULAR = .19;
	}
}
