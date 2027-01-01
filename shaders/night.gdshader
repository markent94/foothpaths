shader_type canvas_item;
// The dark over the valley: a sheet with a warm pool cut out around every light. At night it covers
// everything; in the woods to the east it never lifts.

uniform vec4 lights[32]; // x, y and radius in tiles, then how bright the pool is (0..1)
uniform int light_count = 0;
uniform vec2 sheet = vec2(1.0); // the valley's size in tiles
uniform vec2 gloom = vec2(0.0); // where the woods' own dark begins and where it is complete, as x
uniform float depth = 0.0; // 0 by day, 1 at night
uniform vec4 dark : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 warm : source_color = vec4(1.0);

void fragment() {
	vec2 at = UV * sheet;
	float here = max(depth, 0.96 * smoothstep(gloom.x, gloom.y, at.x));
	float lit = 0.0;
	for (int i = 0; i < light_count; i++) {
		float pool = 1.0 - smoothstep(lights[i].z * 0.45, lights[i].z, distance(at, lights[i].xy));
		lit = max(lit, pool * lights[i].w);
	}
	COLOR = vec4(mix(dark.rgb, warm.rgb, lit * lit), here * mix(dark.a, warm.a, lit));
}
