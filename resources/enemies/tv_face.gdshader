shader_type canvas_item;
// The whole picture is one face against black. Used by the TV image Face.

#include "res://resources/enemies/tv_face.gdshaderinc"

uniform vec2 size = vec2(480.0, 270.0);
uniform float tilt : hint_range(-1.0, 1.0) = 0.16;

void fragment() {
	vec2 at = (UV - 0.5) * vec2(size.x / size.y, -1.0) * 2.0;
	at = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * at;
	at.y -= 0.2;
	vec3 shown = face(at).rgb;
	COLOR = vec4(pow(shown, vec3(1.0 / 2.2)), 1.0);
}
