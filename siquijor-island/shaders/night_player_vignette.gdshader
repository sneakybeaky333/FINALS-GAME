shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec2 player_screen_pos = vec2(550.0, 310.0);
uniform vec2 viewport_size = vec2(1100.0, 620.0);
uniform float strength = 0.0;
uniform vec3 mid_color = vec3(0.14, 0.12, 0.32);
uniform vec3 outer_color = vec3(0.03, 0.05, 0.18);

void fragment() {
	vec2 safe_viewport = max(viewport_size, vec2(1.0));
	vec2 center = player_screen_pos / safe_viewport;
	vec2 delta = SCREEN_UV - center;
	delta.x *= safe_viewport.x / safe_viewport.y;

	float player_falloff = smoothstep(0.18, 0.58, length(delta));
	float screen_edge = smoothstep(0.34, 0.74, distance(SCREEN_UV, vec2(0.5)));
	float darkness = clamp(max(player_falloff, screen_edge * 0.72), 0.0, 1.0);
	vec3 color = mix(mid_color, outer_color, darkness);
	float alpha = darkness * strength * 0.78;

	COLOR = vec4(color, alpha);
}
