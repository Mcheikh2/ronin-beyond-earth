shader_type canvas_item;
render_mode unshaded;

// Star glyphs for the galaxy chart, one MultiMesh instance per star. The quad keeps the same size on
// screen at every zoom (its local vertices are divided by the camera zoom), so the chart stays a chart.
// INSTANCE_CUSTOM: x quad size in pixels, y core radius in pixels, z ring kind (0 none, 1 ring, 2 double
// ring), w ring colour index. COLOR (instance colour) is the core colour and brightness.

uniform float zoom = 1.0;
uniform vec4 ring_colors[6];

varying vec4 data;
varying vec2 local;

void vertex() {
	data = INSTANCE_CUSTOM;
	VERTEX = VERTEX / zoom;
	local = UV * 2.0 - 1.0;
}

void fragment() {
	float d = length(local) * data.x * 0.5;
	float core = 1.0 - smoothstep(data.y - 0.6, data.y + 0.6, d);
	vec3 rgb = COLOR.rgb;
	float a = core * COLOR.a;
	int kind = int(data.z + 0.5);
	if (kind > 0) {
		vec4 rc = ring_colors[clamp(int(data.w + 0.5), 0, 5)];
		float r1 = data.y + 3.2;
		float ring = 1.0 - smoothstep(0.3, 1.0, abs(d - r1));
		if (kind >= 2) {
			ring = max(ring, 1.0 - smoothstep(0.3, 1.0, abs(d - r1 - 3.0)));
		}
		float ra = ring * rc.a;
		rgb = mix(rgb, rc.rgb, clamp(ra * (1.0 - core), 0.0, 1.0));
		a = max(a, ra);
	}
	COLOR = vec4(rgb, a);
}
