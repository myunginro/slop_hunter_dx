shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.6 + p.x * 0.7 + p.z * 0.5) * 0.06 * (1.0 - UV.y);
}

void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = c.rgb * 0.8;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
