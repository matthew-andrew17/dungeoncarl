shader_type canvas_item;
// Closed Guild Hall furniture (entities/props/furniture.gd): the prop under a dust sheet. Its own
// shading survives faintly as lumps in the cloth; diagonal folds run across it in local pixels.

uniform bool covered = false;
uniform vec4 sheet : source_color = vec4(0.68, 0.66, 0.61, 1.0);
varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	if (covered && c.a > 0.0) {
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		float fold = 0.5 + 0.5 * sin(local.x * 0.55 - local.y * 0.3);
		float crease = smoothstep(0.92, 1.0, 0.5 + 0.5 * sin(local.x * 0.35 + local.y * 0.5 + 1.3));
		float shade = 0.62 + 0.3 * lum + 0.12 * fold - 0.18 * crease;
		// Lit from the top: the upper part of the sheet is a touch brighter.
		shade += clamp(-local.y / 60.0, 0.0, 1.0) * 0.08;
		c.rgb = sheet.rgb * shade;
	}
	COLOR = c;
}
