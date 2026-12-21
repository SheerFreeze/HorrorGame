shader_type spatial;
render_mode unshaded, shadows_disabled;
// The same face on a flat card, for the thing behind the player in the TV image Room.

#include "res://resources/enemies/tv_face.gdshaderinc"

uniform float brightness : hint_range(0.0, 4.0) = 1.0;

void fragment() {
	vec4 shown = face((UV - vec2(0.5, 0.42)) * vec2(1.0, -1.8) * 1.75 * vec2(1.0, 0.75));
	if (shown.a < 0.5) {
		discard;
	}
	ALBEDO = shown.rgb * brightness;
}
