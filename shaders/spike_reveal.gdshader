shader_type canvas_item;

uniform float reveal : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 color = texture(TEXTURE, UV);
	float pixel_height = 1.0 / float(textureSize(TEXTURE, 0).y);
	float cutoff = 1.0 - reveal;
	color.a *= step(cutoff - pixel_height, UV.y);
	COLOR = color;
}
