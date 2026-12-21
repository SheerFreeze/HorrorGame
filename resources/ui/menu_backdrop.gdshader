shader_type canvas_item;
// Softens and darkens the frozen game behind a menu, darkest on the left where the words are.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
/** How soft the game gets. 0 keeps it sharp. */
uniform float blur : hint_range(0.0, 5.0) = 2.2;
/** How much of the game's light is left on the right side. */
uniform float brightness : hint_range(0.0, 1.0) = 0.75;
/** How much of it is left on the left side, behind the words. */
uniform float brightness_left : hint_range(0.0, 1.0) = 0.12;
/** 0 keeps the game's colours, 1 makes it grey. */
uniform float grey : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec2 spread = SCREEN_PIXEL_SIZE * exp2(blur);
	vec3 sum = vec3(0.0);
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			sum += textureLod(screen_texture, SCREEN_UV + vec2(float(x), float(y)) * spread * 0.6, blur).rgb;
		}
	}
	vec3 colour = sum / 25.0;
	colour = mix(colour, vec3(dot(colour, vec3(0.299, 0.587, 0.114))), grey);
	colour *= mix(brightness_left, brightness, smoothstep(0.0, 0.65, UV.x));
	COLOR = vec4(colour, 1.0);
}
