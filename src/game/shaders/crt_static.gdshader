shader_type canvas_item;
render_mode unshaded;

uniform float u_time = 0.0;
uniform float u_intensity = 0.20;
uniform vec4 u_tint = vec4(1.0, 0.24, 0.22, 1.0);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	float grain = hash12(floor(uv * vec2(180.0, 110.0)) + floor(u_time * 18.0));
	float scan = 0.5 + 0.5 * sin(uv.y * 240.0 + u_time * 10.0);
	float bar = smoothstep(0.0, 0.09, abs(fract(uv.y - u_time * 0.22) - 0.5));
	float edge_x = smoothstep(0.0, 0.08, uv.x) * smoothstep(1.0, 0.92, uv.x);
	float edge_y = smoothstep(0.0, 0.08, uv.y) * smoothstep(1.0, 0.92, uv.y);
	float vig = 1.0 - edge_x * edge_y;
	float alpha = clamp((grain * 0.45 + (1.0 - scan) * 0.25 + (1.0 - bar) * 0.22 + vig * 0.35) * u_intensity, 0.0, 0.22);
	COLOR = vec4(u_tint.rgb, alpha);
}
