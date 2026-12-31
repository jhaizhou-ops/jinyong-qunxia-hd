shader_type spatial;
// 任务指引光圈：贴地淡金环。受场景天光影响：天空光 + 主光 × 太阳可见度（同 surface_main 的阴影图约定，r+g 打包深度）
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled, blend_mix;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap : filter_nearest, repeat_disable;
uniform vec3 morningkey = vec3(2.1, 1.8, 1.36);
uniform vec3 morningsky = vec3(.48, .62, .85);
uniform float strength = 1.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

float sun_visible(vec3 p) {
	vec3 s = (shadowMatrix * vec4(p, 1.)).xyz * .5 + .5;
	if (max(abs(s.x - .5), abs(s.y - .5)) > .497) return 1.;
	vec4 t = texture(sunMap, vec2(s.x, 1. - s.y));
	return step(s.z - .004, t.r + t.g * (1. / 256.));
}

void fragment() {
	vec2 q = UV * 2. - 1.;
	float r = length(q);
	float band = smoothstep(.60, .72, r) * (1. - smoothstep(.80, .96, r));
	float glow = (1. - smoothstep(.15, .80, r)) * .16;
	float pulse = .78 + .22 * sin(TIME * 2.1);
	float sh = sun_visible(wp + vec3(0., .05, 0.));
	vec3 light = morningsky * .5 + morningkey * .5 * mix(.35, 1., sh);
	ALBEDO = vec3(1., .9, .66) * min(light, vec3(1.3));
	ALPHA = clamp((band * .42 * pulse + glow) * strength, 0., 1.);
}
