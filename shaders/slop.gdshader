shader_type spatial;
// The "AI slop" look: airbrushed gradients, wet gloss, rim glow, never quite still.
instance uniform vec4 clothing : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float seed = 0.0;
instance uniform float flash = 0.0;
instance uniform vec3 tint : source_color = vec3(1.0);

void vertex() {
	float t = TIME * 1.7 + seed;
	VERTEX += NORMAL * (sin(VERTEX.y * 5.0 + t) * 0.03 + sin(VERTEX.x * 9.0 - t * 1.3) * 0.015);
	VERTEX.x += sin(VERTEX.y * 2.0 + t) * 0.04;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 sheen = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + rim * 4.0 + seed + TIME * 0.4);
	vec3 base = mix(pow(COLOR.rgb, vec3(2.2)), clothing.rgb, COLOR.a * clothing.a);
	ALBEDO = mix(mix(base, tint, step(tint.r + tint.g + tint.b, 2.9) * 0.6), vec3(1.0), flash);
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
	CLEARCOAT = 1.0;
	EMISSION = sheen * rim * 0.4 + vec3(flash) * 0.6;
}
