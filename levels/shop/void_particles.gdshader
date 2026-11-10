shader_type canvas_item;

uniform vec4 room_rect = vec4(0.0);

void fragment() {
	vec2 pixel = SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec2 outside = max(max(room_rect.xy - pixel, pixel - room_rect.zw), vec2(0.0));
	// Particles disappear at the building edge instead of crossing over its artwork.
	COLOR.a *= smoothstep(0.0, 8.0, length(outside));
}
