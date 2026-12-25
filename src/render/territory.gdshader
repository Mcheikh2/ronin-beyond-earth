shader_type canvas_item;
render_mode unshaded;

// Territory on the galaxy chart: translucent fills (alpha below 0.5) are hatched with fine diagonal
// strokes in screen space, as a draughtsman would shade a region; border lines (alpha 0.5 and over)
// pass through unchanged.

void fragment() {
	if (COLOR.a < 0.5) {
		float s = step(0.6, fract((FRAGCOORD.x - FRAGCOORD.y) / 6.0));
		COLOR.a *= mix(0.3, 1.0, s);
	}
}
