extends RefCounted
## Exposure, fog and film response shared by the game and its camera tools.
## AgX rolls lamps and lightning off the way film does and leaves detail in
## the dark, where ACES closed every shadow to the same black.

const EXPOSURE := 1.03
const GLOW_LEVELS := [0.,.35,.6,.8,.7,.45,.2]

static func fill(environment: Environment, brightness := 1.05) -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("20394f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("acb9c6")
	environment.ambient_light_energy = .305
	# A fixed indoor reflection field is filtered once at load. The valley
	# itself stays fully 3D, with its own moving lights and reflected traffic.
	var material:=ShaderMaterial.new()
	material.shader=preload("res://duty/north.gdshader")
	var indirect:=Sky.new()
	indirect.radiance_size=Sky.RADIANCE_SIZE_128
	indirect.process_mode=Sky.PROCESS_MODE_QUALITY
	indirect.sky_material=material
	environment.sky=indirect
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_agx_contrast = 1.38
	environment.tonemap_exposure = brightness*EXPOSURE
	environment.fog_enabled = true
	environment.fog_light_color = Color("274259")
	environment.fog_density = 0.015
	environment.fog_sky_affect = 0.3
	# Real light spill from bulbs, dials and tail lamps. Paper and enamel sit
	# below the threshold, so print keeps a hard edge at reading distance.
	environment.glow_enabled = true
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.glow_intensity = .55
	environment.glow_strength = 1.05
	environment.glow_bloom = .02
	environment.glow_hdr_threshold = .82
	environment.glow_hdr_scale = 1.6
	# Glow moves the scene to a linear buffer, where overlapping lamps add up
	# brighter. Take that back in the exposure and let the corners fall off.
	environment.adjustment_enabled = true
	# Contrast belongs to the film above. Any of it here cuts the shadows off at
	# pure black, and a photograph taken in a dark hall has none.
	environment.adjustment_contrast = 1.
	environment.adjustment_saturation = 1.06
	for level in GLOW_LEVELS.size(): environment.set_glow_level(level,GLOW_LEVELS[level])
