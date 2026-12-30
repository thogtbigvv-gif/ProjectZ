shader_type canvas_item;
// Figures keep a pale upper edge in the dark, so that they do not melt into the street.
// `strength` is 0 by day and comes from Daylight.
// What a figure wears is drawn over it from sheets of its own. Where cloth ends in the middle of
// the body, the sheet has an alpha of 254 instead of 255: that is no edge of the figure.

uniform float strength : hint_range(0.0, 4.0) = 0.0;
// Above 0: what lies below the feet of the figure is not drawn. For those who come up out of a stairwell.
uniform float cut_below = 0.0;
uniform vec3 moon : source_color = vec3(0.80, 0.88, 1.0);

varying float height;

void vertex() {
	height = -VERTEX.y;
}

void fragment() {
	if (cut_below > 0.0 && height < 0.0) {
		discard;
	}
	if (strength > 0.0 && COLOR.a > 0.5 && texture(TEXTURE, UV).a > 0.998) {
		float above = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		float beside = texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
		if (min(above, beside) < 0.5) {
			COLOR.rgb = COLOR.rgb + moon * strength * (above < 0.5 ? 1.0 : 0.5);
		}
	}
}
