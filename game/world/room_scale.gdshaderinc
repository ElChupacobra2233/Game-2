// Written by tools/station/office_light.py with the maps that it describes.
const float ROOM_TILES = 7.;
const float ROOM_TINT = 3.57143;
const vec3 ROOM_FIELD_ORIGIN = vec3(-3.72,-0.02,-1.72);
const vec3 ROOM_FIELD_SPAN = vec3(7.44,2.88,5.76);
const vec3 ROOM_FIELD_CELLS = vec3(124.,48.,96.);
const float ROOM_FIELD_LAMP = 0.48614693;
const vec4 ROOM_FIELD_SCALE = vec4(0.12287578,0.20504981,0.041727797,0.025842317);
const float ROOM_FIELD_SMALL = 0.11311404;
const vec3 ROOM_FINE_ORIGIN = vec3(-1.36,0.7,-0.6);
const vec3 ROOM_FINE_SPAN = vec3(2.72,0.68,1.32);
const vec3 ROOM_FINE_CELLS = vec3(136.,34.,66.);
const float ROOM_FINE_LAMP = 7.907367;
const vec4 ROOM_FINE_SCALE = vec4(0.0086606168,0.1160443,0.00057496272,0.00019536045);
const float ROOM_FINE_SMALL = 0.32356629;
const float ROOM_FACE_LAMP = 1.2814596;
const vec4 ROOM_FACE_SCALE = vec4(0.016589393,0.16291044,0.021413591,0.020961172);
const float ROOM_FACE_SMALL = 0.088335918;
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
const vec2 ROOM_VIEW_SHEET = vec2(640.,512.);
const vec3 ROOM_SHARP = vec3(0.,0.,512.);
const vec3 ROOM_SATIN = vec3(512.,0.,128.);
const vec3 ROOM_DULL = vec3(512.,128.,64.);
const vec4 ROOM_VIEW_SCALE = vec4(0.053052852,0.36129374,1.,1.1271551);
const vec4 ROOM_VIEW_MEAN = vec4(0.098266237,0.0056616238,0.060107735,0.00043742188);
const vec4 ROOM_VIEW_X = vec4(0.50063422,0.08808483,-0.25130838,-0.027474036);
const vec4 ROOM_VIEW_Y = vec4(-0.1898715,0.63910706,0.17903225,0.27686868);
const vec4 ROOM_VIEW_Z = vec4(-0.5791572,0.31937337,-0.6643598,0.74181048);
