shader_type canvas_item;
// Actor sprites (docs/ART_DIRECTION.md): palette swap of the authored key colours (skin, outfit,
// accent ramps), a status tint and the white hit flash. Colours are passed as raw sRGB vec3s.

#include "res://assets/shaders/palette_keys.gdshaderinc"

uniform bool swap = false;
uniform vec3 skin = vec3(0.91, 0.706, 0.541);
uniform vec3 outfit = vec3(0.247, 0.757, 0.788);
uniform vec3 accent = vec3(1.0, 0.827, 0.302);
// Contestant gear (ContestantLook): the sprite's hair, tee and sneakers, authored as fixed colours in
// art/make_slice.py PLAYER_PAL (tests/unit/test_art.gd checks they are still in contestant.png).
uniform bool gear = false;
uniform vec3 hair = vec3(0.478, 0.29, 0.165);
uniform vec3 shirt = vec3(0.851, 0.831, 0.78);
uniform vec3 shoes = vec3(0.824, 0.227, 0.227);
const vec3 KEY_HAIR_LIGHT = vec3(122.0, 74.0, 42.0) / 255.0;
const vec3 KEY_HAIR_DARK = vec3(78.0, 46.0, 26.0) / 255.0;
const vec3 KEY_TEE_LIGHT = vec3(217.0, 212.0, 199.0) / 255.0;
const vec3 KEY_TEE_DARK = vec3(170.0, 164.0, 150.0) / 255.0;
const vec3 KEY_SHOE_LIGHT = vec3(210.0, 58.0, 58.0) / 255.0;
const vec3 KEY_SHOE_DARK = vec3(142.0, 34.0, 40.0) / 255.0;
uniform float flash = 0.0;
// rgb + strength.
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);

// The vertex colour (modulate). In fragment(), COLOR already includes the texture, so multiplying the
// recoloured texel by it would tint every swapped colour by its key: use the bare modulate instead.
varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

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
	if (gear && c.a > 0.0) {
		if (is_key(c.rgb, KEY_HAIR_LIGHT)) c.rgb = hair;
		else if (is_key(c.rgb, KEY_HAIR_DARK)) c.rgb = hair * 0.64;
		else if (is_key(c.rgb, KEY_TEE_LIGHT)) c.rgb = shirt;
		else if (is_key(c.rgb, KEY_TEE_DARK)) c.rgb = shirt * 0.78;
		else if (is_key(c.rgb, KEY_SHOE_LIGHT)) c.rgb = shoes;
		else if (is_key(c.rgb, KEY_SHOE_DARK)) c.rgb = shoes * 0.68;
	}
	c.rgb = mix(c.rgb, tint.rgb, tint.a);
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	COLOR = c * modulate;
}
