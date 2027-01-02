shader_type spatial;

instance uniform vec4 clothing : source_color = vec4(1.0, 1.0, 1.0, 0.0);

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(base, clothing.rgb * (0.72 + COLOR.r * 0.28), COLOR.a * clothing.a);
	ROUGHNESS = 0.86;
}
