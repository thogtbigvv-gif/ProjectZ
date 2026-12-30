shader_type canvas_item;
// Every footprint is one instance and shows one cell of the sheet: INSTANCE_CUSTOM holds
// its column and row. How much is left of it is in the instance's colour.

uniform vec2 cells = vec2(16.0, 4.0);

void vertex() {
	UV = (vec2(UV.x, 1.0 - UV.y) + INSTANCE_CUSTOM.xy) / cells;
}
