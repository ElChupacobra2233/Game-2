shader_type spatial;
render_mode unshaded,cull_disabled;
// Map a straight cable of unit length into the hanging loop between
// the coin box and the handset. Its anchors are in local booth space.
uniform vec3 end = vec3(-.129,.77,.219);
uniform float sag = .2;
varying float side;
void vertex() {
    vec3 foot = vec3(-.223,.589,.154);
    float t = VERTEX.y;
    float bend = t * (1.-t) * 4.;
    vec3 offset = vec3(-.046,-sag,.119);
    vec3 path = mix(foot,end,t)+offset*bend;
    vec3 tangent = normalize(end-foot+offset*(4.-8.*t));
    vec3 x = normalize(cross(tangent,vec3(.0,.0,1.)));
    vec3 y = cross(tangent,x);
    VERTEX = path+x*VERTEX.x+y*VERTEX.z;
    side = NORMAL.z;
}
void fragment(){
    ALBEDO = vec3(.031,.045,.056)+max(.0,side)*vec3(.039,.094,.122);
}
