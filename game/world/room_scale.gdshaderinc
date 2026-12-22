// Written by tools/station/office_light.py with the maps that it describes.
const float ROOM_TILES = 7.;
const float ROOM_TINT = 3.57143;
const vec3 ROOM_FIELD_ORIGIN = vec3(-3.72,-0.02,-1.72);
const vec3 ROOM_FIELD_SPAN = vec3(7.44,2.88,5.76);
const vec3 ROOM_FIELD_CELLS = vec3(124.,48.,96.);
const float ROOM_FIELD_LAMP = 0.76234402;
const vec4 ROOM_FIELD_SCALE = vec4(0.12354642,0.22316184,0.04283538,0.027100395);
const float ROOM_FIELD_SMALL = 0.12751232;
const vec3 ROOM_FINE_ORIGIN = vec3(-1.36,0.7,-0.6);
const vec3 ROOM_FINE_SPAN = vec3(2.72,0.68,1.32);
const vec3 ROOM_FINE_CELLS = vec3(136.,34.,66.);
const float ROOM_FINE_LAMP = 19.503545;
const vec4 ROOM_FINE_SCALE = vec4(0.0060338463,0.13502917,0.00075894253,0.00036122364);
const float ROOM_FINE_SMALL = 0.32734805;
const float ROOM_FACE_LAMP = 2.7783399;
const vec4 ROOM_FACE_SCALE = vec4(0.013148191,0.1991114,0.030844391,0.023282315);
const float ROOM_FACE_SMALL = 0.063623162;
// Offset and size of each chart in the three face sheets.
const vec4 ROOM_NORTH = vec4(0.0018939394,0.0015772871,0.56060606,0.17981073);
const vec4 ROOM_SOUTH = vec4(0.0018939394,0.18454259,0.56060606,0.17981073);
const vec4 ROOM_WEST = vec4(0.56628788,0.0015772871,0.43181818,0.17981073);
const vec4 ROOM_EAST = vec4(0.56628788,0.18454259,0.43181818,0.17981073);
const vec4 ROOM_FLOOR = vec4(0.0018939394,0.36750789,0.56060606,0.35962145);
const vec4 ROOM_CEILING = vec4(0.56628788,0.36750789,0.42045455,0.26971609);
const vec4 ROOM_DESK = vec4(0.0018939394,0.73028391,0.80018939,0.26735016);
// The pictures for reflections: where they were taken, the brightest value of
// each source, and the mean and the lean of its light at that place.
const vec3 ROOM_VIEW = vec3(0.12,1.06,0.22);
const vec2 ROOM_VIEW_SHEET = vec2(384.,256.);
const vec3 ROOM_SHARP = vec3(0.,0.,256.);
const vec3 ROOM_SATIN = vec3(256.,0.,128.);
const vec3 ROOM_DULL = vec3(256.,128.,64.);
const vec4 ROOM_VIEW_SCALE = vec4(0.18670259,0.9038295,1.,0.83306444);
const vec4 ROOM_VIEW_MEAN = vec4(0.11497628,0.0033148483,0.060168219,0.00045825684);
const vec4 ROOM_VIEW_X = vec4(0.50373619,0.068123769,-0.25870046,-0.021686901);
const vec4 ROOM_VIEW_Y = vec4(-0.19750616,0.61287358,0.1725737,0.26786384);
const vec4 ROOM_VIEW_Z = vec4(-0.58327439,0.33893033,-0.67206401,0.75767259);
