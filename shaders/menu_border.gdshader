shader_type canvas_item;

void fragment() {
	vec4 pixel = COLOR;
	float brightest = max(pixel.r, max(pixel.g, pixel.b));
	float darkest = min(pixel.r, min(pixel.g, pixel.b));
	// Recolor the saturated border; leave the dark center and black outlines alone.
	if (brightest - darkest > 0.05) {
		// Title crimson #DC143C has hue 348 degrees: R high, G low, B 20% between.
		// Retain each pixel's value and saturation so the painted texture survives.
		pixel.rgb = vec3(brightest, darkest, mix(darkest, brightest, 0.2));
	}
	COLOR = pixel;
}
