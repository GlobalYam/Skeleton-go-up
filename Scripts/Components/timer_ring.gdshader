shader_type spatial;
// Up to 4 thin arcs on a flat quad, such as round a character's feet. Each fills clockwise from the
// top as its timer runs out. TimerRing sets everything below every frame from its TimerRingArc list
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

const int MAX_ARCS = 4;
const float TAU_ = 6.28318530718;

// How visible the part still running is, against the filled part
uniform float track_alpha : hint_range(0.0, 1.0) = 0.2;
// How much wider an arc gets at the top of its ready pulse, as a share of the quad's half width
uniform float pulse_width = 0.05;

uniform int arc_count = 0;
uniform vec4 arc_color[MAX_ARCS] : source_color;
// Radii as a share of the quad's half width
uniform float arc_inner[MAX_ARCS];
uniform float arc_outer[MAX_ARCS];
uniform float arc_progress[MAX_ARCS];
uniform float arc_alpha[MAX_ARCS];
uniform float arc_pulse[MAX_ARCS];

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// 0 at the top of the quad, growing clockwise to 1
	float turn = fract(atan(p.x, -p.y) / TAU_ + 1.0);

	vec3 color = vec3(0.0);
	float alpha = 0.0;
	for (int i = 0; i < MAX_ARCS; i++) {
		if (i >= arc_count) {
			break;
		}
		float pulse = arc_pulse[i];
		float grow = pulse * pulse_width;
		float inside = step(arc_inner[i] - grow, r) * step(r, arc_outer[i] + grow);
		float filled = step(turn, arc_progress[i]);
		float a = inside * arc_alpha[i] * mix(track_alpha, 1.0, filled) * arc_color[i].a;
		if (a > alpha) {
			alpha = a;
			color = mix(arc_color[i].rgb, vec3(1.0), pulse * 0.6);
		}
	}
	ALBEDO = color;
	ALPHA = alpha;
}
