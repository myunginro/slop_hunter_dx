shader_type spatial;
// The sandbox: grey panels with glowing lines every metre, brighter every five.
uniform vec3 base : source_color = vec3(0.16, 0.17, 0.18);
uniform vec3 line : source_color = vec3(0.55, 0.85, 0.95);
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Box-filtered lines, so they fade instead of shimmering far away.
float lines(vec2 p, float every, float width) {
	vec2 q = p / every;
	vec2 blur = fwidth(q) + 0.0001;
	vec2 wide = max(vec2(width / every), blur);
	vec2 d = abs(fract(q - 0.5) - 0.5);
	vec2 l = (1.0 - smoothstep(wide * 0.5, wide * 0.5 + blur, d)) * clamp(width / every / wide, 0.0, 1.0);
	return max(l.x, l.y);
}

void fragment() {
	vec3 n = abs(normalize(wn));
	vec2 p = n.y > 0.6 ? wp.xz : (n.x > n.z ? wp.zy : wp.xy);
	float fine = lines(p, 1.0, 0.025);
	float bold = lines(p, 5.0, 0.07);
	ALBEDO = base;
	EMISSION = line * (fine * 0.22 + bold * 0.9);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
}
