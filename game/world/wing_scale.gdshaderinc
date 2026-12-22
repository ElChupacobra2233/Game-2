// Written by tools/station/wing_light.py with the maps that it describes.
const vec3 WING_LOW = vec3(0.92,0.,4.156);
const vec3 WING_HIGH = vec3(4.75,2.85,7.97);
const vec2 WING_WALLS = vec2(1.056,4.156);	// West and north wall.
const vec3 WING_ORIGIN = vec3(0.86,-0.02,4.06);
const vec3 WING_SPAN = vec3(4.,2.9,4.);
const vec3 WING_CELLS = vec3(80.,58.,80.);
const vec4 WING_FIELD_SCALE = vec4(0.1118824,0.01411082,0.002755936,1.461625);
const vec4 WING_FACE_SCALE = vec4(0.01777511,0.0008954236,0.005921356,0.4917883);
// Offset and size of each chart in the three face sheets.
const vec4 WING_NORTH = vec4(0.002024291,0.001623377,0.4959514,0.2962662);
const vec4 WING_EAST = vec4(0.5020243,0.001623377,0.4939271,0.2962662);
const vec4 WING_SOUTH = vec4(0.002024291,0.3019481,0.4959514,0.2962662);
const vec4 WING_WEST = vec4(0.5020243,0.3019481,0.4939271,0.2962662);
const vec4 WING_FLOOR = vec4(0.002024291,0.6022727,0.4959514,0.3961039);
const vec4 WING_CEILING = vec4(0.5020243,0.6022727,0.4959514,0.3961039);
// The lamps, for their highlights: both tubes, then the row in the hood. The
// colours are radiances in a level of one.
const vec3 WING_TUBE_A = vec3(1.993,2.455,5.137);
const vec3 WING_TUBE_B = vec3(3.313,2.455,5.137);
const vec3 WING_TUBE_C = vec3(1.993,2.455,5.309);
const vec3 WING_TUBE_D = vec3(3.313,2.455,5.309);
const float WING_TUBE_RADIUS = 0.0185;
const vec3 WING_TUBE_NEW = vec3(0.7631214,0.9539017,0.8203555);
const vec3 WING_TUBE_OLD = vec3(0.6152185,0.5860144,0.4444231);
const vec3 WING_ROW_A = vec3(4.118,2.214,5.262);
const vec3 WING_ROW_B = vec3(4.118,2.214,6.758);
const float WING_ROW_RADIUS = 0.0145;
const vec3 WING_ROW = vec3(0.2981818,0.1789091,0.07752727);
const vec3 WING_DUE = vec3(0.9036998,0.5820003,0.1969467);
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
const vec4 WING_VIEW_SCALE = vec4(0.2565736,0.07846786,0.2023389,1.003048);
const vec4 WING_VIEW_MEAN = vec4(0.004581976,0.0002073966,2.231239e-05,0.03742937);
const vec4 WING_VIEW_X = vec4(-0.04270723,0.7883944,-0.7265173,-0.8472535);
const vec4 WING_VIEW_Y = vec4(0.7039516,0.3890572,0.4791244,-0.09378794);
const vec4 WING_VIEW_Z = vec4(-0.564154,-0.03595874,-0.1985259,-0.2041718);
