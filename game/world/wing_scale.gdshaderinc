// Written by tools/station/wing_light.py with the maps that it describes.
const vec3 WING_LOW = vec3(0.92,0.,4.156);
const vec3 WING_HIGH = vec3(4.75,2.85,7.97);
const vec2 WING_WALLS = vec2(1.056,4.156);	// West and north wall.
const vec3 WING_ORIGIN = vec3(0.86,-0.02,4.06);
const vec3 WING_SPAN = vec3(4.,2.9,4.);
const vec3 WING_CELLS = vec3(80.,58.,80.);
const vec4 WING_FIELD_SCALE = vec4(0.1277516,0.01774232,0.002565347,1.966901);
const vec4 WING_FACE_SCALE = vec4(0.01760923,0.000908886,0.006004752,0.4955761);
const vec4 WING_NEAR_SCALE = vec4(0.0179798,0.006399553,0.0001568482,0.1520564);		// For the charts below this height in the sheet.
const float WING_NEAR = 0.7738693;
// Offset and size of each chart in the three face sheets, and how those places
// are found in the sheet with the wear of the walls.
const vec4 WING_NORTH = vec4(0.002016129,0.001256281,0.4939516,0.2292714);
const vec4 WING_EAST = vec4(0.5,0.001256281,0.4919355,0.2292714);
const vec4 WING_SOUTH = vec4(0.002016129,0.2336683,0.4939516,0.2292714);
const vec4 WING_WEST = vec4(0.5,0.2336683,0.4919355,0.2292714);
const vec4 WING_FLOOR = vec4(0.002016129,0.4660804,0.4939516,0.3065327);
const vec4 WING_CEILING = vec4(0.5,0.4660804,0.4939516,0.3065327);
const vec4 WING_BOARD = vec4(0.002016129,0.7751256,0.5836694,0.2135678);
const vec4 WING_CONSOLE = vec4(0.5907258,0.7751256,0.3770161,0.138191);
const vec4 WING_RACKS = vec4(0.5907258,0.9158291,0.2137097,0.07851759);
const vec2 WING_WEAR = vec2(1.,1.292208);
// Middle and size of the board, of the face of the console and of the terminal
// frame. WING_PANEL_UP is the upward edge of the console's face, in y and z.
const vec3 WING_BOARD_AT = vec3(4.466,1.46,6.01);
const vec2 WING_BOARD_SIZE = vec2(2.26,1.33);
const vec3 WING_PANEL = vec3(2.18,1.148,4.671);
const vec2 WING_PANEL_SIZE = vec2(1.46,0.86);
const vec2 WING_PANEL_UP = vec2(0.95938,-0.282117);
const vec3 WING_RACKS_AT = vec3(2.813,1.678,7.925);
const vec2 WING_RACKS_SIZE = vec2(1.89,1.12);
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
const vec4 WING_VIEW_SCALE = vec4(0.2528632,0.07846858,0.2027287,1.003048);
const vec4 WING_VIEW_MEAN = vec4(0.004636853,0.0002205625,2.54667e-05,0.03888245);
const vec4 WING_VIEW_X = vec4(-0.03449688,0.7708959,-0.6849227,-0.8152613);
const vec4 WING_VIEW_Y = vec4(0.6827157,0.3653796,0.4679093,-0.08543093);
const vec4 WING_VIEW_Z = vec4(-0.5574126,-0.03913642,-0.1974171,-0.2059093);
