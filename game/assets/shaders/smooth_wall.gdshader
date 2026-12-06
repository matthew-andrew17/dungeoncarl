shader_type canvas_item;
// Free-form wall pieces (world/smooth_walls.gd), textured from the biome's own wall tile so any
// outline wears the same bricks. The texture is a wall block tile: a 32x16 cap diamond on top of a
// left (down-left facing) and right (down-right facing) face, each 16 px wide and size.y - 16 tall.
// Vertex COLOR carries: r = brightness / 2, g = 1 for the left face's texture (0 right), b = 1 cap.
// Faces: UV = (screen x, height above the ground). Caps: UV = pixel in the tile's cap diamond.

varying vec4 v_data;

void vertex() {
	v_data = COLOR;
}

void fragment() {
	ivec2 size = textureSize(TEXTURE, 0);
	float block = float(size.y - 16);
	vec4 c;
	if (v_data.b > 0.5) {
		c = texelFetch(TEXTURE, clamp(ivec2(floor(UV)), ivec2(0), size - 1), 0);
		// The diamond's own border pixels can be clear; take the stone just inside instead.
		if (c.a < 0.5) {
			vec2 inward = UV + normalize(vec2(16.0, 8.0) - UV + vec2(0.001)) * 2.0;
			c = texelFetch(TEXTURE, clamp(ivec2(floor(inward)), ivec2(0), size - 1), 0);
		}
		c.a = 1.0;
	} else {
		// Brick rows follow the face's own base line; columns repeat every 16 px like the tiles do.
		float x = mod(UV.x, 16.0);
		bool left = v_data.g > 0.5;
		float base = left ? 8.0 + block + x * 0.5 : 16.0 + block - x * 0.5;
		float tx = left ? x : 16.0 + x;
		c = texelFetch(TEXTURE, clamp(ivec2(int(tx), int(floor(base - UV.y - 0.001))), ivec2(0), size - 1), 0);
		c.rgb *= v_data.r * 2.0;
	}
	COLOR = c;
}
