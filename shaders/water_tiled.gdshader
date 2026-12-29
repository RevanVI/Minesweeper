shader_type canvas_item;

const float WATER_THRESHOLD = 0.9;
uniform float water_color_intensity = 1.0;
uniform float waves_strength = 1.0;
uniform float waves_speed = 0.1;
uniform float distortion = 0.01;
uniform sampler2D water_texture: filter_nearest, repeat_enable;
uniform sampler2D water_mask: filter_nearest;
uniform sampler2D noise_tex: filter_nearest, repeat_enable;
/** Noise texture size in pixels. Set in float */
uniform float noise_tex_size = 512.0;
/** Tile size in pixels. Set in float. MUST match tile size in atlas*/
uniform float tile_size = 16.0;

varying vec2 world_uv;
varying vec4 v_modulate;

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
	vec2 cell_uv = get_cell_uv(UV, TEXTURE_PIXEL_SIZE);
	
	float mask_value = texture(water_mask, cell_uv).r;
	// shift mask a little up to create water depth in world space to differ between same tiles
	if (mask_value < WATER_THRESHOLD) {
		vec2 world_noise_val = 2.0 * texture(noise_tex, world_uv / noise_tex_size).rg - vec2(1.0);
		vec2 shifted_uv = cell_uv;
		// can exceed [0, 1] range, be careful with values
		shifted_uv.y += clamp(0.07 * sin(TIME * 2.0) * world_noise_val.g + 0.04, 0, 1.0);
		mask_value = texture(water_mask, shifted_uv).r;
	}
	
	// apply water texture only for water masked pixels
	if (mask_value > WATER_THRESHOLD) {
		// base water noise for visuals
		// add some world coordinates shift for a bit of differentiation
		vec2 noise_val = 2.0 * texture(noise_tex, cell_uv + world_uv / noise_tex_size + waves_speed * TIME).rg - vec2(1.0);
		
		vec2 tileset_uv = UV + noise_val * distortion;
		// exclude pixels that move beyond original/notshifted water mask to avoid bleeding artifacts
		// be careful with mask on tile edge - it will bleed in neighbours
		if (texture(water_mask, get_cell_uv(tileset_uv, TEXTURE_PIXEL_SIZE)).r < WATER_THRESHOLD)
			tileset_uv = UV;
		COLOR = texture(TEXTURE, tileset_uv) * v_modulate;
		
		COLOR.rgb *= texture(water_texture, cell_uv + world_uv / noise_tex_size + noise_val * waves_strength).rgb * water_color_intensity;
	}
	// else COLOR remains as is
}