// Lays a pane over whatever has been drawn behind it, which is already there with
// all the air up to the eye in it, and in display values. seen is what the pane
// itself sends out, held the share of the view it keeps back, behind the light
// that comes to it from the far side. The share and the colour are such that both
// the bright mist behind a car and the black of a seat come through right.
// Needs night.gdshaderinc, and a material with blend_premul_alpha.
void night_pane(vec3 seen, float held, vec3 behind, vec2 pixel, out vec3 colour, out float share) {
	float clear = night_clear(night_eye,night_point);
	vec3 air = night_air(night_eye,night_point,vec3(0.));
	vec3 own = seen*clear+air*held;
	vec3 light = behind*clear+air;
	vec3 dark_ = night_film(air);
	vec3 light_ = night_film(light);
	vec3 less_ = night_film(own+light*(1.-held));
	vec3 least = night_film(own+air*(1.-held));
	const vec3 GREY = vec3(.27,.63,.10);
	// Where there is hardly any difference behind it the plain share will do.
	float through = clamp((dot(less_-least,GREY)+.01*(1.-held))/(max(0.,dot(light_-dark_,GREY))+.01),0.,1.);
	float noise = fract(52.9829189*fract(dot(pixel+5.588238*mod(floor(TIME*60.),64.),vec2(.06711056,.00583715))));
	colour = max(vec3(0.),less_-light_*through+(noise-.5)*.0045);
	share = 1.-through;
}
