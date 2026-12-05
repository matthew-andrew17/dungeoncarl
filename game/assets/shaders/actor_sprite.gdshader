shader_type canvas_item;
// Actor sprites (docs/ART_DIRECTION.md): palette swap of the authored key colours (skin, outfit,
// accent ramps), a status tint and the white hit flash. Colours are passed as raw sRGB vec3s.

#include "res://assets/shaders/palette_keys.gdshaderinc"

uniform bool swap = false;
uniform vec3 skin = vec3(0.91, 0.706, 0.541);
uniform vec3 outfit = vec3(0.247, 0.757, 0.788);
uniform vec3 accent = vec3(1.0, 0.827, 0.302);
uniform float flash = 0.0;
// rgb + strength.
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);

bool is_key(vec3 c, vec3 key) {
	return distance(c, key) < 0.01;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (swap && c.a > 0.0) {
		if (is_key(c.rgb, KEY_SKIN_LIGHT)) c.rgb = skin;
		else if (is_key(c.rgb, KEY_SKIN_MID)) c.rgb = skin * 0.82;
		else if (is_key(c.rgb, KEY_SKIN_DARK)) c.rgb = skin * 0.6;
		else if (is_key(c.rgb, KEY_OUTFIT_LIGHT)) c.rgb = mix(outfit, vec3(1.0), 0.3);
		else if (is_key(c.rgb, KEY_OUTFIT_MID)) c.rgb = outfit;
		else if (is_key(c.rgb, KEY_OUTFIT_DARK)) c.rgb = outfit * 0.62;
		else if (is_key(c.rgb, KEY_ACCENT_LIGHT)) c.rgb = accent;
		else if (is_key(c.rgb, KEY_ACCENT_DARK)) c.rgb = accent * 0.7;
	}
	c.rgb = mix(c.rgb, tint.rgb, tint.a);
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	COLOR = c * COLOR;
}
