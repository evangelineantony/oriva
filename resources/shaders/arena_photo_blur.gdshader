shader_type canvas_item;

uniform float blur_amount : hint_range(0.0, 6.0) = 2.2;

void fragment() {
	vec2 ps = TEXTURE_PIXEL_SIZE * blur_amount;
	vec4 col = vec4(0.0);
	col += texture(TEXTURE, UV + vec2(-ps.x, -ps.y)) * 0.0625;
	col += texture(TEXTURE, UV + vec2(0.0,   -ps.y)) * 0.125;
	col += texture(TEXTURE, UV + vec2(ps.x,  -ps.y)) * 0.0625;
	col += texture(TEXTURE, UV + vec2(-ps.x,  0.0))  * 0.125;
	col += texture(TEXTURE, UV)                      * 0.25;
	col += texture(TEXTURE, UV + vec2(ps.x,   0.0))  * 0.125;
	col += texture(TEXTURE, UV + vec2(-ps.x,  ps.y)) * 0.0625;
	col += texture(TEXTURE, UV + vec2(0.0,    ps.y)) * 0.125;
	col += texture(TEXTURE, UV + vec2(ps.x,   ps.y)) * 0.0625;
	COLOR = col * COLOR;
}
