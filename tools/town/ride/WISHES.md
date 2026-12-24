# Wishes of the ride

1. `game/town/air/`, the rain shader: a roof that drives. `air.gd` patches the shader at run time (`shelter()`). Wanted in the shader itself:

       uniform mat4 cab;
       uniform vec3 cab_half = vec3(0.);
       if (covered(p.xz)>p.y+.02 || all(lessThan(abs((cab*vec4(p,1.)).xyz),cab_half))) strength = 0.;

2. `game/town/open_air.gd`: `_plate`, `_plant`, `_add`, `_done`, `finish` and `road._stuff` are used from outside. Please keep their names, or make them public.
3. `game/town/people/`: please keep the material names and shader values of `cloth.gdshaderinc`; the cab swaps the shader and copies them.
4. Done: the doors, the starter and the dying engine come with `sound.travel`. The ride no longer plays its own.
5. `game/town/people/`, from a second pair of eyes: the seated one under the blanket reads as a smooth lump without folds, edge or hem. Sol's shins are white in the head lamps and end without shoes, so he seems to float.
