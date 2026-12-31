shader_type canvas_item;
// Chunky pixels, few colors, and speckles (dithering) to mix them.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float pixel_size = 3.0;
uniform float color_levels = 9.0;
uniform float speckle = 1.0;
uniform float brightness = 1.35;
uniform float contrast = 1.15;
uniform float saturation = 1.2;
uniform float crunch = 0.6;
uniform vec2 scroll = vec2(0.0);

const float DOTS[16] = float[](
	0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

vec3 block(sampler2D from, vec2 cell, vec2 texel) {
	vec2 middle = (cell + 0.5) * pixel_size;
	float d = pixel_size * 0.25;
	return (texture(from, (middle + vec2(-d, -d)) * texel).rgb
		+ texture(from, (middle + vec2(d, -d)) * texel).rgb
		+ texture(from, (middle + vec2(-d, d)) * texel).rgb
		+ texture(from, (middle + vec2(d, d)) * texel).rgb) * 0.25;
}

void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / pixel_size);
	vec2 texel = SCREEN_PIXEL_SIZE;
	vec3 color = block(screen, cell, texel);
	vec3 around = (block(screen, cell + vec2(1.0, 0.0), texel) + block(screen, cell - vec2(1.0, 0.0), texel)
		+ block(screen, cell + vec2(0.0, 1.0), texel) + block(screen, cell - vec2(0.0, 1.0), texel)) * 0.25;
	color += (color - around) * crunch;

	color = pow(max(color, 0.0), vec3(1.0 / brightness));
	float grey = dot(color, vec3(0.3, 0.59, 0.11));
	color = mix(vec3(grey), color, saturation);
	color = clamp((color - 0.35) * contrast + 0.35, 0.0, 1.0);

	vec2 spot = mod(cell + scroll, 4.0);
	float dot_level = (DOTS[int(spot.y) * 4 + int(spot.x)] + 0.5) / 16.0;
	float steps = color_levels - 1.0;
	COLOR = vec4(clamp(floor(color * steps + mix(0.5, dot_level, speckle)) / steps, 0.0, 1.0), 1.0);
}
