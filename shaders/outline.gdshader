shader_type canvas_item;

// 1px outline around any sprite, so characters separate from busy ground.
uniform vec4 outline_color : source_color = vec4(0.06, 0.04, 0.09, 1.0);

void fragment() {
	if (texture(TEXTURE, UV).a < 0.5) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float neighbors = texture(TEXTURE, UV + vec2(px.x, 0.0)).a
			+ texture(TEXTURE, UV - vec2(px.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, px.y)).a
			+ texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		if (neighbors > 0.5) {
			COLOR = outline_color;
		}
	}
	// HDR 2D doesn't clip bright colors, so the modulate hit flash would bloom instead of going solid.
	COLOR = min(COLOR, vec4(1.0));
}
