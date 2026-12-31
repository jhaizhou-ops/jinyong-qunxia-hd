shader_type canvas_item;
// 载入页底图（江上孤舟，jhz 定 B）：两层雾缓慢横飘、水面微光、整幅极慢推近
uniform sampler2D art : filter_linear_mipmap, repeat_disable;
uniform vec2 cover_scale = vec2(1.0);   // 底图按铺满裁切：屏幕 UV → 图 UV 的缩放
uniform vec2 focus = vec2(0.5);         // 裁切中心（图 UV）：竖屏时偏向小船，横屏居中
uniform float t = 0.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * n(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	float zoom = 1.0 + 0.03 * (0.5 - 0.5 * cos(t * 0.05));   // 约两分钟一呼一吸
	vec2 uv = (UV - 0.5) / (cover_scale * zoom) + focus;
	// 水面（地平线下的江面）：很轻的横向波动，和缓慢移动的明暗起伏（不叠高光纹样）
	float water = smoothstep(0.54, 0.58, uv.y) * (1.0 - smoothstep(0.66, 0.72, uv.y)) * smoothstep(0.30, 0.45, uv.x);
	uv.x += water * 0.0012 * sin(uv.y * 260.0 + t * 1.2);
	vec3 c = texture(art, uv).rgb;
	float ripple = fbm(vec2(uv.x * 18.0 - t * 0.15, uv.y * 90.0));
	c *= 1.0 + water * (ripple - 0.5) * 0.10;
	// 雾：远层慢、近层快，越往下越浓
	vec3 mist = vec3(0.96, 0.91, 0.82);
	float f1 = fbm(vec2(uv.x * 3.0 + t * 0.012, uv.y * 6.0));
	float f2 = fbm(vec2(uv.x * 2.0 - t * 0.02, uv.y * 4.0 + 3.0));
	float band1 = smoothstep(0.30, 0.55, uv.y) * (1.0 - smoothstep(0.62, 0.8, uv.y));
	float band2 = smoothstep(0.55, 0.95, uv.y);
	c = mix(c, mist, clamp(band1 * smoothstep(0.45, 0.8, f1) * 0.45 + band2 * smoothstep(0.35, 0.75, f2) * 0.55, 0.0, 0.8));
	COLOR = vec4(c, 1.0);
}
