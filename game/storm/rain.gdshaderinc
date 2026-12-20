// Millimetre-scale tracks stay on the pane as a heavy bead gains speed.
// Each run leaves a narrowing meniscus instead of moving its whole trail.
vec4 rivulet(vec2 p,float t,float grit) {
    float channel = p.x*17.31;
    float lane = floor(channel)+19.;
    vec3 random = fract(lane*vec3(.271,.483,.373));
    random += dot(random,random.zxy+27.59);
    vec3 seed = fract((random.xxy+random.yxx)*random.zyx);
    float phase = fract(t*(.047+.121*seed.y) + seed.z);
    float tip = phase*2.441-.171+.017*sin(phase*63.+seed.x*4.)+.026*sin(phase*16.+seed.y*3.);
    float behind = tip-p.y;
    float extent = .116+seed.z*.441;
    // The forward rim ends at 1.25 * 4.63 / 721 metres, just over
    // 8 mm. The trailing film ends at extent, at least 116 mm back.
    // Beyond both edges the slope, body and highlights are all zero.
    if(behind<-.009 || behind>extent) return vec4(.0);
    float weave = sin(p.y*17.35+seed.y*9.)*2.73+sin(p.y*53.1+seed.x*37.)*.92;
    float offset = (fract(channel)-.5+.596*(seed.x-.5))*57.77+weave+(grit-.5)*6.97;
    float x = abs(offset);
    float width = 2.19+seed.y*2.44;
    float bead = length(vec2(x,behind*721.))/width;
    float cap = 1.-smoothstep(.54,1.18,bead);
    float trace = (1.-smoothstep(.017,extent,behind))*smoothstep(.0,.007,behind);
    float stroke = 1.-smoothstep(.0,.38+trace*1.96,x);
    float body = max(cap,trace*stroke);
    vec2 grad = vec2(offset/width,clamp(behind*631./width,-1.,1.));
    float highlight = (1.-smoothstep(.0,.49,abs(bead-.76)))*(.24+.76*smoothstep(-.001,.004,behind));
    float edge = trace*stroke*min(1.,.19+abs(grit-.5)*4.19);
    return vec4((grad-.28)*body*.74,body,highlight+edge*.48);
}
