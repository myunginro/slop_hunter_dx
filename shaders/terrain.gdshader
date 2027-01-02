shader_type spatial;
// World-space triplanar ground: dry grass on the flats, dirt on slopes, rock where it is steep or dug.
uniform sampler2D fine : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D broad : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float plain = 0.0; // 1 on meshes without vertex colours
varying vec3 wp;
varying vec3 wn;
varying vec2 more; // asphalt, red sand

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	more = UV * (1.0 - plain);
}

float tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).r * w.x + texture(t, p.xz).r * w.y + texture(t, p.xy).r * w.z;
}

void fragment() {
	vec2 weights = COLOR.rg * (1.0 - plain);
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	float a = tri(fine, wp * 0.45, w);
	float b = tri(broad, wp * 0.06, w);
	float c = tri(fine, wp * 1.7, w);
	float detail = a * 0.6 + c * 0.4;
	vec3 grass = mix(vec3(0.105, 0.115, 0.045), vec3(0.24, 0.20, 0.095), smoothstep(0.3, 0.7, b)) * (0.45 + detail * 1.1);
	vec3 dirt = mix(vec3(0.13, 0.092, 0.06), vec3(0.24, 0.18, 0.125), a) * (0.55 + c * 0.9);
	vec3 rock = mix(vec3(0.13, 0.125, 0.115), vec3(0.32, 0.30, 0.27), a) * (0.5 + c);
	float slope = 1.0 - n.y + (a - 0.5) * 0.25;
	float d = clamp(max(smoothstep(0.1, 0.24, slope), weights.y * 1.5) + smoothstep(0.62, 0.72, b * 0.7 + a * 0.35), 0.0, 1.0);
	float r = clamp(max(smoothstep(0.42, 0.6, slope), weights.x * 1.3), 0.0, 1.0);
	vec3 base = mix(mix(grass, dirt, d), rock, r);
	// Red rock: bands of colour that follow the height, like layers of old mud.
	float band = fract(wp.y * 0.23 + b * 0.5);
	vec3 red = mix(vec3(0.30, 0.135, 0.075), vec3(0.46, 0.27, 0.155), smoothstep(0.2, 0.5, band) - smoothstep(0.7, 0.9, band));
	red = mix(red, vec3(0.42, 0.29, 0.18), smoothstep(0.75, 0.95, n.y)) * (0.55 + detail * 0.9);
	base = mix(base, red, clamp(more.y * 1.3, 0.0, 1.0));
	// Roads: tar with cracks, and dust in the corners.
	float crack = smoothstep(0.035, 0.0, abs(a - 0.47)) * step(0.5, b);
	vec3 tarmac = vec3(0.075, 0.075, 0.08) * (0.65 + detail * 0.7) * (1.0 - crack * 0.7);
	tarmac = mix(tarmac, dirt, smoothstep(0.56, 0.75, b) * 0.6);
	base = mix(base, tarmac, smoothstep(0.35, 0.65, more.x) * (1.0 - smoothstep(0.25, 0.5, slope)));
	vec2 vein = clamp(COLOR.ba * (1.0 - plain) * 1.4, 0.0, 1.0);
	float relic = vein.x * vein.y;
	float traces = smoothstep(0.55, 0.62, fract((wp.x + wp.z) * 2.3) * 0.5 + a * 0.5);
	base = mix(base, mix(vec3(0.03, 0.12, 0.07), vec3(0.55, 0.42, 0.12), traces), vein.x);
	base = mix(base, vec3(0.012, 0.011, 0.014), vein.y * (1.0 - relic));
	ALBEDO = mix(base, vec3(0.7, 0.45, 0.08) * (0.4 + c), relic);
	EMISSION = vec3(0.9, 0.5, 0.1) * relic * smoothstep(0.5, 0.75, c) * 0.8 + vec3(0.1, 0.5, 0.25) * vein.x * (1.0 - relic) * traces * 0.12;
	ROUGHNESS = mix(0.96, 0.12, vein.y * (1.0 - relic));
	SPECULAR = mix(0.2, 0.7, vein.y);
}
