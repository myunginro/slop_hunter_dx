shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ripple : repeat_enable, filter_linear_mipmap;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz * 0.05;
	float a = texture(ripple, p + TIME * 0.008).r;
	float b = texture(ripple, p * 1.7 - TIME * 0.011).r;
	vec3 n = normalize(vec3((a - 0.5) * 0.35, 1.0, (b - 0.5) * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).xyz);
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = mix(vec3(0.03, 0.065, 0.06), vec3(0.09, 0.13, 0.12), a * b * 2.0);
	ALPHA = mix(0.72, 0.95, edge);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
