shader_type canvas_item;
// Eyes that have just opened: the whole picture out of focus. `amount` 0 is sharp.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float amount : hint_range(0.0, 6.0) = 0.0;

void fragment() {
	// A few taps around the point, each already softened, so it never looks blocky.
	vec2 step_size = SCREEN_PIXEL_SIZE * pow(2.0, amount);
	vec3 sum = textureLod(screen, SCREEN_UV, amount).rgb * 2.0;
	sum += textureLod(screen, SCREEN_UV + step_size * vec2(1.0, 0.4), amount).rgb;
	sum += textureLod(screen, SCREEN_UV + step_size * vec2(-0.4, 1.0), amount).rgb;
	sum += textureLod(screen, SCREEN_UV + step_size * vec2(-1.0, -0.4), amount).rgb;
	sum += textureLod(screen, SCREEN_UV + step_size * vec2(0.4, -1.0), amount).rgb;
	COLOR = vec4(sum / 6.0, 1.0);
}
