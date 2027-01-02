shader_type canvas_item;
// The great cold buries the ground: where the noise is lower than `cover` there is snow already,
// with a darker rim as long as it is rising.

uniform sampler2D rise : repeat_enable, filter_nearest;
uniform float cover = 0.0;
varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float high = texture(rise, floor(place) * vec2(1.0, 2.0) / vec2(textureSize(rise, 0))).r;
	vec4 snow = texture(TEXTURE, UV);
	snow.a *= step(high, cover);
	snow.rgb *= mix(1.0, 0.86, step(cover - 0.03, high) * step(cover, 0.995));
	COLOR *= snow;
}
