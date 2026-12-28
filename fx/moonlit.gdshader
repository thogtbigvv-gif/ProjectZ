shader_type canvas_item;
// Figures keep a pale upper edge in the dark, so that they do not melt into the street.
// `strength` is 0 by day and comes from Daylight.

uniform float strength : hint_range(0.0, 4.0) = 0.0;
uniform vec3 moon : source_color = vec3(0.80, 0.88, 1.0);

void fragment() {
	if (strength > 0.0 && COLOR.a > 0.5) {
		float above = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		float beside = texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
		if (min(above, beside) < 0.5) {
			COLOR.rgb = COLOR.rgb + moon * strength * (above < 0.5 ? 1.0 : 0.5);
		}
	}
}
