shader_type canvas_item;

// HDR 2D doesn't clip bright colors, so the modulate hit flash would bloom instead of going solid.
void fragment() {
	COLOR = min(COLOR, vec4(1.0));
}
