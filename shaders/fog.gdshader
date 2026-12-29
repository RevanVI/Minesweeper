shader_type canvas_item;

const int OCTAVES = 4;
uniform sampler2D tile_mask: filter_nearest;
/** Tile size in pixels. Set in float. MUST match tile size in atlas*/
uniform float tile_size = 16.0;

/** Base color of backround */
uniform vec4 base_color: source_color;
uniform sampler2D fog_tex: filter_nearest, repeat_enable;
/** Fog texture size in pixels. Set in float */
uniform float fog_tex_size = 256.0;
uniform vec4 fog_color : source_color;
uniform float strength = 1.0;

uniform bool use_noise = false;
uniform sampler2D noise_tex: filter_nearest, repeat_enable;
/** Noise texture size in pixels. Set in float */
uniform float noise_tex_size = 512.0;

group_uniforms debug;
uniform bool show_no_color = false;
uniform bool show_only_noise = false;

varying vec2 world_uv;
varying vec4 v_modulate;


float rand(vec2 coord, float seed) {
	coord = mod(coord, 10000.0); //TODO: to avoid artifacts in noise, research later
	float res = fract(sin(dot(coord.xy, vec2(12.9898, 78.233))) *
					(43758.5453123 + seed));
	return res;
}

float noise(vec2 coord, float seed) {
	vec2 i = floor(coord);
	vec2 f = fract(coord);

	float a = rand(i, seed);
	float b = rand(i + vec2(1.0, 0.0), seed);
	float c = rand(i + vec2(0.0, 1.0), seed);
	float d = rand(i + vec2(1.0, 1.0), seed);

	vec2 cubic = f * f * (3.0 - 2.0 * f);

	return mix(mix(a,b,cubic.x), mix(c,d,cubic.x), cubic.y);
}

float fbm(vec2 coord, int octaves, float seed) {
	float value = 0.0;
	float scale = 0.65;

	for(int i = 0; i < octaves ; i++) {
		value += noise(coord, seed) * scale;
		coord *= 1.5;
		scale *= 0.5;
	}
	return value;
}

vec2 get_cell_uv(vec2 uv, vec2 pixel_size) {
	// scale uv from tile map [0, 1] to cell values [0, 1]
	// pixel_size = 1 / atlas_size_px
	// tile_size = tile_size_px
	vec2 ut = uv;
	ut.x = mod(uv.x, pixel_size.x * tile_size) / pixel_size.x / tile_size;
	ut.y = mod(uv.y, pixel_size.y * tile_size) / pixel_size.y / tile_size;
	return ut;
}


void vertex() {
	// get world UV to pixel shader - basically pixel position in world
	world_uv = (MODEL_MATRIX*vec4(VERTEX, 0.0, 1.0)).xy;
	v_modulate = COLOR;
}

void fragment() {
	vec2 grid_uv = floor(world_uv + vec2(TIME * 2.0, 0.0));
	float fog_value = texture(fog_tex, grid_uv / fog_tex_size).r;
	
	// used to darken fog
	float noise_value = 1.0;
	if (use_noise) {
		noise_value = texture(noise_tex, grid_uv / noise_tex_size).r;
		noise_value *= sin(TIME * 0.25) * 0.25 + 0.8;
	}

	float time_steps = mod(TIME, 4.0);
	float strength_mod = sin(time_steps * PI * 0.5) * 0.45 * fbm(grid_uv, OCTAVES, 12.0);
	float fog_density = fog_value * noise_value * (strength + strength_mod);

	//quantization
	fog_density = floor(fog_density * 8.0) / 8.0;
	fog_density = clamp(fog_density, 0.0, 1.0);
	
	// black - fog, white - atlas
	float mask = texture(tile_mask, get_cell_uv(UV, TEXTURE_PIXEL_SIZE)).r;
	COLOR.rgb = mix(base_color.rgb, COLOR.rgb, mask);
	COLOR.rgb = mix(COLOR.rgb, fog_color.rgb * fog_density, fog_density * (1.0 - mask));
	COLOR.rgb *= v_modulate.rgb;
	
	if (show_no_color) {
		COLOR.rgb = vec3(fog_density);
	}
	if (show_only_noise) {
		COLOR.rgb = vec3(noise_value);
	}
}