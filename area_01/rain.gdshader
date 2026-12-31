shader_type spatial;
render_mode unshaded, shadows_disabled;
// Raindrops, only drawn above the ground outside: not in the laundry and not over the black.

uniform vec4 color : source_color = vec4(0.5, 0.56, 0.66, 0.22);

// Each one: left, back, right, front (metres).
const vec4 OUTSIDE[5] = vec4[](
	vec4(-6.0, -32.0, 6.0, 25.0), vec4(-24.0, 1.5, -6.0, 5.5), vec4(-24.0, -17.0, -18.0, 1.5),
	vec4(-18.0, -17.0, -16.0, -6.0), vec4(6.0, -32.0, 19.0, -20.0));

varying float seen;

void vertex() {
	vec2 spot = MODEL_MATRIX[3].xz;
	seen = 0.0;
	for (int i = 0; i < 5; i++) {
		if (spot.x > OUTSIDE[i].x && spot.y > OUTSIDE[i].y && spot.x < OUTSIDE[i].z && spot.y < OUTSIDE[i].w) {
			seen = 1.0;
		}
	}
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a * seen;
}
