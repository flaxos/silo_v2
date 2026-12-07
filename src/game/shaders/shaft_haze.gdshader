shader_type canvas_item;
render_mode unshaded;

uniform float u_time = 0.0;
uniform float u_intensity = 0.08;
uniform vec4 u_haze_col = vec4(0.16, 0.21, 0.25, 1.0);

void fragment() {
	vec2 uv = UV;
	float w1 = sin(uv.y * 14.0 - u_time * 0.35 + uv.x * 4.0) * 0.5 + 0.5;
	float w2 = cos(uv.y * 23.0 + u_time * 0.22 - uv.x * 6.0) * 0.5 + 0.5;
	float depth_grad = smoothstep(0.08, 0.96, uv.y);
	float center_shaft = exp(-pow((uv.x - 0.5) * 4.2, 2.0));
	float mist = mix(0.45, 1.0, (w1 * 0.6 + w2 * 0.4));
	float alpha = clamp((depth_grad * 0.65 + center_shaft * 0.35) * mist * u_intensity, 0.0, 0.16);
	COLOR = vec4(u_haze_col.rgb, alpha);
}
