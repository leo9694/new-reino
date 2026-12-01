shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, fog_disabled;

uniform vec3 density = vec3(1.0);
uniform float intensity = 0.7;
uniform float feather = 0.72;
uniform float horizon = 72.0;

varying float strength;

void vertex() {
	float limit = UV2.y < 0.5 ? density.x : (UV2.y < 1.5 ? density.y : density.z);
	strength = step(UV2.x, limit) * intensity;
}

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	float disk = 1.0 - smoothstep(1.0 - feather, 1.0, dot(offset, offset));
	float fade = 1.0 - smoothstep(horizon * 0.68, horizon, length(VERTEX));
	float amount = strength * disk * fade;
	if (amount < 0.003) {
		discard;
	}
	ALBEDO = mix(vec3(1.0), vec3(0.40, 0.46, 0.55), amount * 0.60);
	ALPHA = 1.0;
}
