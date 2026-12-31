shader_type canvas_item;
// Night over the map: a dark sheet with a warm pool cut out around every light.

uniform vec4 lights[64]; // x, y and radius in tiles, then how bright the pool is (0..1)
uniform int light_count = 0;
uniform vec2 sheet = vec2(1.0); // the map's size in tiles
uniform float depth = 0.0; // 0 by day, 1 at night
uniform vec4 dark : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 warm : source_color = vec4(1.0);

void fragment() {
	vec2 at = UV * sheet;
	float lit = 0.0;
	for (int i = 0; i < light_count; i++) {
		float pool = 1.0 - smoothstep(lights[i].z * 0.4, lights[i].z, distance(at, lights[i].xy));
		lit = max(lit, pool * lights[i].w);
	}
	COLOR = vec4(mix(dark.rgb, warm.rgb, lit * lit), depth * mix(dark.a, warm.a, lit));
}
