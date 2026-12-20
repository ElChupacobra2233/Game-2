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

vec3 grain(vec3 q) {
	return texture(fibers,q.xy).rgb*weights.z+
		texture(fibers,q.xz).rgb*weights.y+
		texture(fibers,q.yz).rgb*weights.x;
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (part<=1) {
		vec3 tile = grain(skin*44.)-.5;
		float pores = tile.r;
		vec3 dermal = texture(dermis,skin.xy*20.8).rgb*weights.z+
			texture(dermis,skin.xz*20.8).rgb*weights.y+
			texture(dermis,skin.zy*20.8).rgb*weights.x;
		float hair = smoothstep(.052,.116,skin.x)*dermal.g;
		float line = dermal.r;
		float dry = part==0?1.:.13;
		float lip = smoothstep(.84,.92,UV.y)*(1.-smoothstep(.971,1.,abs(UV.x)));
		vec3 detail = tile.b*vec3(.043,.036,.029)+vec3(.027*pores);
		float nails = part==1 ? .35 : 1.;
		float crease = texture(fibers,vec2(skin.x+skin.z,skin.y-.28*skin.z)*13.).b-.5;
		detail += .029*crease;
		float height = .000138*nails*(pores+.22*crease) + .00024*hair - .000177*line*dry;
		NORMAL = relief(NORMAL,VERTEX,height);
		float blanch = (1.-smoothstep(.032,.062,skin.x))*pressure;
		ALBEDO = base*(part==0?.84:.88)+detail+blanch*vec3(.023,.035,.026);
		ALBEDO *= 1. - dry*(.46*hair+.28*line);
		if (part==1) {
			float ridges = sin(47.*UV.x+.70*UV.y);
			ALBEDO = mix(ALBEDO,vec3(.857,.675,.567),.18*lip) + ridges*.008;
		}
		float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		EMISSION = ALBEDO*vec3(.114,.082,.065)*(1.+.63*edge);
		if (lit) {
			vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
			vec3 light = normalize(vec3(.485,1.1032,-.149)-world);
			float gloss = max(.0,dot(ray,light));
			float surface = max(.0,dot(mat3(INV_VIEW_MATRIX)*NORMAL,light));
			vec3 bounce = normalize(vec3(.43,.83,.47));
			float bounce_spec = pow(max(.0,dot(ray,bounce)),24.);
			EMISSION += vec3(.102,.08,.065)*bounce_spec;
			EMISSION += vec3(1.,.695,.482)*(.167*pow(gloss,21.)+.11*pow(gloss,63.)+.044*surface);
			EMISSION += ALBEDO*vec3(.102,.083,.071);
		}
		SPECULAR = part==0?.315:.34;
		ROUGHNESS = part==0?.549+.22*pores:.433+.052*pores;
	} else if (part==5) {
		vec3 tile = grain(skin*42.)-.5;
		vec3 broad = grain(skin*13.)-.5;
		float scuff = texture(dermis,skin.xy*17.).b;
		float chip = max(scuff*.8,smoothstep(.171,.36,.85*tile.b+.34*broad.r));
		float dry = step(.098,UV.x);
		vec3 maple = vec3(.81,.53,.30);
		ALBEDO = mix(base*(1.+.32*tile.b),maple,dry*chip);
		NORMAL = relief(NORMAL,VERTEX,tile.r*.00003-.00018*chip);
		ROUGHNESS = mix(.32,.72,chip+.13*(1.-dry));
		float hilite = pow(max(.0,dot(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL),normalize(vec3(.43,.83,.47)))),23.);
		EMISSION = lit?ALBEDO*.24 + vec3(.132,.091,.064)*hilite:vec3(0.);
		SPECULAR = .36;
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
