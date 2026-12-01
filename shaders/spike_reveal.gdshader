shader_type canvas_item;

uniform float reveal : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	float offset = floor((1.0 - reveal) * size.y + 0.5) / size.y;
	vec2 spike_uv = UV - vec2(0.0, offset);
	vec2 pixel = floor(spike_uv * size) + 0.5;
	vec4 color = texture(TEXTURE, spike_uv);
	// Follow the center spike's silhouette where it touches its neighbors.
	float upper = clamp(pixel.y / 39.0, 0.0, 1.0);
	float base = clamp((pixel.y - 39.0) / 28.0, 0.0, 1.0);
	float left = mix(75.0, 56.0, upper) - 7.0 * base;
	float right = 81.0 - 4.0 * base;
	color.a *= step(0.0, spike_uv.y) * step(left, pixel.x) * (1.0 - step(right, pixel.x));
	COLOR = color;
}
