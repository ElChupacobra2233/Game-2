// Written by tools/station/wing_light.py with the maps that it describes.
const vec3 WING_LOW = vec3(0.92,0.,4.156);
const vec3 WING_HIGH = vec3(4.75,2.85,7.97);
const vec2 WING_WALLS = vec2(1.056,4.156);	// West and north wall.
const vec3 WING_ORIGIN = vec3(0.86,-0.02,4.06);
const vec3 WING_SPAN = vec3(4.,2.9,4.);
const vec3 WING_CELLS = vec3(80.,58.,80.);
const vec4 WING_FIELD_SCALE = vec4(0.1082322,0.01437144,0.002903898,1.4673);
const vec4 WING_FACE_SCALE = vec4(0.0176554,0.000910776,0.006004837,0.4956473);
// Offset and size of each chart in the three face sheets.
const vec4 WING_NORTH = vec4(0.002016129,0.001623377,0.4939516,0.2962662);
const vec4 WING_EAST = vec4(0.5,0.001623377,0.4919355,0.2962662);
const vec4 WING_SOUTH = vec4(0.002016129,0.3019481,0.4939516,0.2962662);
const vec4 WING_WEST = vec4(0.5,0.3019481,0.4919355,0.2962662);
const vec4 WING_FLOOR = vec4(0.002016129,0.6022727,0.4939516,0.3961039);
const vec4 WING_CEILING = vec4(0.5,0.6022727,0.4939516,0.3961039);
// The lamps, for their highlights: both tubes, then the row in the hood. The
// colours are radiances in a level of one.
const vec3 WING_TUBE_A = vec3(1.993,2.455,5.137);
const vec3 WING_TUBE_B = vec3(3.313,2.455,5.137);
const vec3 WING_TUBE_C = vec3(1.993,2.455,5.309);
const vec3 WING_TUBE_D = vec3(3.313,2.455,5.309);
const float WING_TUBE_RADIUS = 0.0185;
const vec3 WING_TUBE_NEW = vec3(0.6868092,0.9539017,0.9062066);
const vec3 WING_TUBE_OLD = vec3(0.5668439,0.5860144,0.4867509);
const vec3 WING_ROW_A = vec3(4.118,2.214,5.262);
const vec3 WING_ROW_B = vec3(4.118,2.214,6.758);
const float WING_ROW_RADIUS = 0.0145;
const vec3 WING_ROW = vec3(0.2981818,0.1789091,0.07752727);
const vec3 WING_DUE = vec3(0.8936743,0.574772,0.1969467);
// Colours of the two weak sources.
const vec3 WING_LENS = vec3(3.456806,0.3629646,0.07604973);
const vec3 WING_HALL = vec3(0.9570828,0.9969613,1.156475);
// The pictures for reflections: where they were taken, the brightest value of
// each source, and the mean and the lean of its light at that place.
const vec3 WING_VIEW = vec3(2.72,1.42,6.02);
const vec2 WING_VIEW_SHEET = vec2(384.,256.);
const vec3 WING_SHARP = vec3(0.,0.,256.);
const vec3 WING_SATIN = vec3(256.,0.,128.);
const vec3 WING_DULL = vec3(256.,128.,64.);
const vec4 WING_VIEW_SCALE = vec4(0.2528684,0.07846851,0.2027287,1.003048);
const vec4 WING_VIEW_MEAN = vec4(0.004661796,0.0002185441,2.590505e-05,0.03886059);
const vec4 WING_VIEW_X = vec4(-0.03579827,0.7706227,-0.6931401,-0.8172564);
const vec4 WING_VIEW_Y = vec4(0.6800406,0.3670325,0.4675334,-0.08597814);
const vec4 WING_VIEW_Z = vec4(-0.560941,-0.04015197,-0.2008232,-0.2075521);
