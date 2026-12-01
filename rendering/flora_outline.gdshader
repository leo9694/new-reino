shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform vec2 pixel_shift;
uniform vec4 ink : source_color = vec4(1.0, 0.055, 0.08, 1.0);

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view;
	// Offset the silhouette in pixels and keep it just behind the opaque specimen.
	vec4 behind = PROJECTION_MATRIX * vec4(view.xyz - vec3(0.0, 0.0, max(0.035, -view.z * 0.085)), 1.0);
	clip.z = behind.z * clip.w / behind.w;
	clip.xy += pixel_shift * (2.0 / VIEWPORT_SIZE) * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = ink.rgb;
	ALPHA = ink.a;
}
